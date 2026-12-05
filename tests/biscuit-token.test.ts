import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { network } from "hardhat";
import { stringToHex } from "viem";

const decodeBase64 = (input: string) => Buffer.from(input, "base64").toString("utf8");
const toBigInt = (value: bigint | number) => (typeof value === "bigint" ? value : BigInt(value));
const zeroAddress = "0x0000000000000000000000000000000000000000" as const;
const zeroHash = "0x0000000000000000000000000000000000000000000000000000000000000000" as const;

const words = ["alpha", "beta", "gamma"];
const letters = stringToHex("ABC");
const digits = stringToHex("DEF");
const collectionEntropy =
  "0x0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f20" as const;
const invalidEntropy =
  "0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff" as const;

type WalletClient = Awaited<
  ReturnType<typeof network.connect>
>["viem"]["getWalletClients"] extends () => Promise<(infer T)[]>
  ? T
  : never;
type ViemHarness = Awaited<ReturnType<typeof network.connect>>["viem"];

async function deployFont(viem: ViemHarness, owner: WalletClient) {
  const font = await viem.deployContract("BiscuitFont", [owner.account.address]);
  await font.write.addLetters([letters], { account: owner.account });
  await font.write.addDigits([digits], { account: owner.account });
  await font.write.lockFontData({ account: owner.account });
  return font;
}

async function deployBuilder(viem: ViemHarness, owner: WalletClient) {
  const font = await deployFont(viem, owner);
  const mnemonic = await viem.deployContract("MockMnemonic", [words]);
  const builder = await viem.deployContract("BiscuitBuilder", [
    owner.account.address,
    font.address,
    mnemonic.address,
  ]);
  await builder.write.lockFont({ account: owner.account });
  await builder.write.lockMnemonic({ account: owner.account });
  return { builder, font, mnemonic };
}

async function configureMint(viem: ViemHarness, owner: WalletClient, tokenAddress: `0x${string}`) {
  const token = await viem.getContractAt("BiscuitToken", tokenAddress);
  await token.write.lockBuilder({ account: owner.account });
  const commitment = (await token.read.computeEntropyCommitment([
    collectionEntropy,
  ])) as `0x${string}`;
  await token.write.setEntropyCommitment([commitment], { account: owner.account });
  await token.write.lockEntropyCommitment({ account: owner.account });
}

describe("BiscuitToken (unit)", async () => {
  const { viem } = await network.connect();
  const publicClient = await viem.getPublicClient();
  const [owner, receiver, other] = await viem.getWalletClients();

  it("constructor: sets owner, builder, and royalties", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    const contractOwner = (await token.read.owner()) as string;
    const storedBuilder = (await token.read.builder()) as string;
    assert.equal(contractOwner.toLowerCase(), owner.account.address.toLowerCase());
    assert.equal(storedBuilder.toLowerCase(), builder.address.toLowerCase());

    const royalty = (await token.read.royaltyInfo([1n, 10_000n])) as [string, bigint];
    assert.equal(royalty[0].toLowerCase(), receiver.account.address.toLowerCase());
    assert.equal(royalty[1], 500n);
  });

  it("constructor: enforces the royalty fee cap", async () => {
    const { builder } = await deployBuilder(viem, owner);

    await assert.rejects(
      viem.deployContract("BiscuitToken", [
        owner.account.address,
        receiver.account.address,
        1001n,
        builder.address,
      ]),
      /Royalty too high/,
    );
  });

  it("setBuilder: onlyOwner + emits event", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const { builder: builderB } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await viem.assertions.revertWithCustomError(
      token.write.setBuilder([builderB.address], { account: other.account }),
      token,
      "OwnableUnauthorizedAccount",
    );

    const hash = await token.write.setBuilder([builderB.address], { account: owner.account });
    const receipt = await publicClient.waitForTransactionReceipt({ hash });
    const events = await publicClient.getContractEvents({
      address: token.address,
      abi: token.abi,
      eventName: "BuilderUpdated",
      fromBlock: receipt.blockNumber,
      toBlock: receipt.blockNumber,
    });

    assert.equal(events.length, 1);
    const event = events[0];
    if (!event.args) throw new Error("Missing event args");
    assert.equal(String(event.args[0]).toLowerCase(), builder.address.toLowerCase());
    assert.equal(String(event.args[1]).toLowerCase(), builderB.address.toLowerCase());
  });

  it("setBuilder: rejects addresses without contract code", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await viem.assertions.revertWithCustomError(
      token.write.setBuilder([zeroAddress], { account: owner.account }),
      token,
      "InvalidBuilderContract",
    );
  });

  it("lockBuilder: requires immutable builder dependencies", async () => {
    const font = await deployFont(viem, owner);
    const mnemonic = await viem.deployContract("MockMnemonic", [words]);
    const mutableBuilder = await viem.deployContract("BiscuitBuilder", [
      owner.account.address,
      font.address,
      mnemonic.address,
    ]);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      mutableBuilder.address,
    ]);

    await viem.assertions.revertWithCustomError(
      token.write.lockBuilder({ account: owner.account }),
      token,
      "BuilderDependenciesNotLocked",
    );
  });

  it("lockBuilder: onlyOwner + sets flag + emits", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const { builder: builderB } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await viem.assertions.revertWithCustomError(
      token.write.lockBuilder({ account: other.account }),
      token,
      "OwnableUnauthorizedAccount",
    );

    const hash = await token.write.lockBuilder({ account: owner.account });
    const receipt = await publicClient.waitForTransactionReceipt({ hash });
    const events = await publicClient.getContractEvents({
      address: token.address,
      abi: token.abi,
      eventName: "BuilderLocked",
      fromBlock: receipt.blockNumber,
      toBlock: receipt.blockNumber,
    });

    assert.equal(events.length, 1);
    const locked = (await token.read.isBuilderLocked()) as boolean;
    assert.equal(locked, true);

    await assert.rejects(
      token.write.setBuilder([builderB.address], { account: owner.account }),
      /Builder is locked/,
    );
  });

  it("entropy commitment: must be configured and locked by the owner", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);
    await token.write.lockBuilder({ account: owner.account });
    const commitment = (await token.read.computeEntropyCommitment([
      collectionEntropy,
    ])) as `0x${string}`;

    await viem.assertions.revertWithCustomError(
      token.write.setEntropyCommitment([commitment], { account: other.account }),
      token,
      "OwnableUnauthorizedAccount",
    );
    await viem.assertions.revertWithCustomError(
      token.write.setEntropyCommitment([zeroHash], { account: owner.account }),
      token,
      "EmptyEntropyCommitment",
    );

    await token.write.setEntropyCommitment([commitment], { account: owner.account });
    await viem.assertions.revertWithCustomError(
      token.write.lockEntropyCommitment({ account: other.account }),
      token,
      "OwnableUnauthorizedAccount",
    );
    await token.write.lockEntropyCommitment({ account: owner.account });

    await viem.assertions.revertWithCustomError(
      token.write.setEntropyCommitment([commitment], { account: owner.account }),
      token,
      "EntropyCommitmentAlreadyLocked",
    );
  });

  it("setMintActive/setBurnActive: onlyOwner", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await viem.assertions.revertWithCustomError(
      token.write.setMintActive([true], { account: other.account }),
      token,
      "OwnableUnauthorizedAccount",
    );

    await viem.assertions.revertWithCustomError(
      token.write.setBurnActive([true], { account: other.account }),
      token,
      "OwnableUnauthorizedAccount",
    );

    await configureMint(viem, owner, token.address);
    await token.write.setMintActive([true], { account: owner.account });
    await token.write.setBurnActive([true], { account: owner.account });

    assert.equal(await token.read.isMintActive(), true);
    assert.equal(await token.read.isBurnActive(), true);
  });

  it("safeMint: enforces mint active, price, and max supply", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await assert.rejects(
      token.write.safeMint([1n], { account: owner.account, value: 0n }),
      /Biscuit Mint Not Active/,
    );

    await configureMint(viem, owner, token.address);
    await token.write.setMintActive([true], { account: owner.account });

    await assert.rejects(
      token.write.safeMint([1n], { account: owner.account, value: 0n }),
      /Insufficient ETH/,
    );

    const maxSupply = (await token.read.MAX_SUPPLY()) as bigint | number;
    await assert.rejects(
      token.write.safeMint([toBigInt(maxSupply) + 1n], { account: owner.account, value: 0n }),
      /Exceeds token supply/,
    );
  });

  it("safeMint: hides seeds until the committed entropy is revealed", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await configureMint(viem, owner, token.address);
    await token.write.setMintActive([true], { account: owner.account });
    const price = (await token.read.PRICE()) as bigint | number;
    const quantity = 2n;
    await token.write.safeMint([quantity], {
      account: owner.account,
      value: toBigInt(price) * quantity,
    });

    const totalSupply = (await token.read.totalSupply()) as bigint | number;
    assert.equal(toBigInt(totalSupply), quantity);

    const ownerOf0 = (await token.read.ownerOf([0n])) as string;
    assert.equal(ownerOf0.toLowerCase(), owner.account.address.toLowerCase());

    const pendingSeed = (await token.read.seeds([0n])) as {
      mnemonicSeed?: `0x${string}`;
      mnemonicStrength?: bigint | number;
      0?: `0x${string}`;
      1?: bigint | number;
    };
    assert.equal(toBigInt(pendingSeed.mnemonicStrength ?? pendingSeed[1] ?? 0n), 0n);
    await viem.assertions.revertWithCustomError(
      token.read.tokenURI([0n]),
      token,
      "EntropyNotRevealed",
    );
    await viem.assertions.revertWithCustomError(
      token.write.revealEntropy([collectionEntropy], { account: other.account }),
      token,
      "MintStillActive",
    );

    await token.write.setMintActive([false], { account: owner.account });
    await viem.assertions.revertWithCustomError(
      token.write.revealEntropy([invalidEntropy], { account: other.account }),
      token,
      "InvalidEntropyReveal",
    );
    await token.write.revealEntropy([collectionEntropy], { account: other.account });

    const seed0 = (await token.read.seeds([0n])) as {
      mnemonicSeed?: `0x${string}`;
      mnemonicStrength?: bigint | number;
      0?: `0x${string}`;
      1?: bigint | number;
    };
    const strength = toBigInt(seed0.mnemonicStrength ?? seed0[1] ?? 0n);
    assert.ok(strength >= 32n && strength <= 256n);

    const seed1 = (await token.read.seeds([1n])) as {
      mnemonicSeed?: `0x${string}`;
      0?: `0x${string}`;
    };
    assert.notEqual(seed0.mnemonicSeed ?? seed0[0], seed1.mnemonicSeed ?? seed1[0]);

    await viem.assertions.revertWithCustomError(
      token.write.setMintActive([true], { account: owner.account }),
      token,
      "MintFinalized",
    );
  });

  it("burn: requires burn active and ownership", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await configureMint(viem, owner, token.address);
    await token.write.setMintActive([true], { account: owner.account });
    const price = (await token.read.PRICE()) as bigint | number;
    await token.write.safeMint([1n], { account: owner.account, value: toBigInt(price) });

    await assert.rejects(
      token.write.burn([0n], { account: owner.account }),
      /Burning is not active/,
    );

    await token.write.setBurnActive([true], { account: owner.account });
    const hash = await token.write.burn([0n], { account: owner.account });
    const receipt = await publicClient.waitForTransactionReceipt({ hash });
    const events = await publicClient.getContractEvents({
      address: token.address,
      abi: token.abi,
      eventName: "BiscuitBurned",
      fromBlock: receipt.blockNumber,
      toBlock: receipt.blockNumber,
    });
    assert.equal(events.length, 1);

    await assert.rejects(token.read.ownerOf([0n]));
  });

  it("burn: does not replenish the lifetime mint allowance", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await configureMint(viem, owner, token.address);
    await token.write.setMintActive([true], { account: owner.account });
    await token.write.setBurnActive([true], { account: owner.account });

    const price = toBigInt((await token.read.PRICE()) as bigint | number);
    const maxSupply = toBigInt((await token.read.MAX_SUPPLY()) as bigint | number);
    const batchSize = 64n;

    for (let minted = 0n; minted < maxSupply; minted += batchSize) {
      const quantity = maxSupply - minted < batchSize ? maxSupply - minted : batchSize;
      await token.write.safeMint([quantity], {
        account: owner.account,
        value: price * quantity,
      });
    }

    await token.write.burn([0n], { account: owner.account });
    assert.equal(toBigInt((await token.read.totalSupply()) as bigint | number), maxSupply - 1n);

    await assert.rejects(
      token.write.safeMint([1n], { account: owner.account, value: price }),
      /Exceeds token supply/,
    );
  });

  it("tokenURI/generateSVGImage/svg: require token existence", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await assert.rejects(token.read.tokenURI([0n]), /URI query for nonexistent token/);
    await assert.rejects(token.read.generateSVGImage([0n]), /URI query for nonexistent token/);
    await assert.rejects(token.read.svg([0n]), /URI query for nonexistent token/);
  });

  it("tokenURI/generateSVGImage/svg: render minted token", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await configureMint(viem, owner, token.address);
    await token.write.setMintActive([true], { account: owner.account });
    const price = (await token.read.PRICE()) as bigint | number;
    await token.write.safeMint([1n], { account: owner.account, value: toBigInt(price) });

    await token.write.setMintActive([false], { account: owner.account });
    await token.write.revealEntropy([collectionEntropy], { account: other.account });

    const tokenUri = (await token.read.tokenURI([0n])) as string;
    const encoded = tokenUri.split(",")[1];
    const json = JSON.parse(decodeBase64(encoded)) as { image: string };
    assert.ok(json.image.startsWith("data:image/svg+xml;base64,"));

    const image = (await token.read.generateSVGImage([0n])) as string;
    const svg = (await token.read.svg([0n])) as string;
    const decoded = decodeBase64(image);
    assert.equal(decoded, svg);
    assert.ok(svg.includes("alpha"));
  });

  it("setDefaultRoyalty: onlyOwner and fee cap", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await viem.assertions.revertWithCustomError(
      token.write.setDefaultRoyalty([receiver.account.address, 500n], { account: other.account }),
      token,
      "OwnableUnauthorizedAccount",
    );

    await assert.rejects(
      token.write.setDefaultRoyalty([receiver.account.address, 2000n], { account: owner.account }),
      /Royalty too high/,
    );

    const hash = await token.write.setDefaultRoyalty([receiver.account.address, 250n], {
      account: owner.account,
    });
    const receipt = await publicClient.waitForTransactionReceipt({ hash });
    const events = await publicClient.getContractEvents({
      address: token.address,
      abi: token.abi,
      eventName: "DefaultRoyaltySet",
      fromBlock: receipt.blockNumber,
      toBlock: receipt.blockNumber,
    });

    assert.equal(events.length, 1);
    const royalty = (await token.read.royaltyInfo([1n, 10_000n])) as [string, bigint];
    assert.equal(royalty[1], 250n);
  });

  it("supportsInterface: ERC721 & ERC2981", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    const ERC721_ID = "0x80ac58cd" as const;
    const ERC2981_ID = "0x2a55205a" as const;
    const ERC165_ID = "0x01ffc9a7" as const;

    assert.equal(await token.read.supportsInterface([ERC721_ID]), true);
    assert.equal(await token.read.supportsInterface([ERC2981_ID]), true);
    assert.equal(await token.read.supportsInterface([ERC165_ID]), true);
  });

  it("withdraw: onlyOwner and non-zero balance", async () => {
    const { builder } = await deployBuilder(viem, owner);
    const token = await viem.deployContract("BiscuitToken", [
      owner.account.address,
      receiver.account.address,
      500n,
      builder.address,
    ]);

    await assert.rejects(
      token.write.withdraw({ account: owner.account }),
      /No ether left to withdraw/,
    );

    await configureMint(viem, owner, token.address);
    await token.write.setMintActive([true], { account: owner.account });
    const price = (await token.read.PRICE()) as bigint | number;
    await token.write.safeMint([1n], { account: owner.account, value: toBigInt(price) });

    const balanceBefore = await publicClient.getBalance({ address: token.address });
    assert.equal(balanceBefore, toBigInt(price));

    await token.write.withdraw({ account: owner.account });
    const balanceAfter = await publicClient.getBalance({ address: token.address });
    assert.equal(balanceAfter, 0n);
  });
});
