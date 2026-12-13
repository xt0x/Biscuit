import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";
import { getAddress, isAddress, stringToHex, toHex } from "viem";
import { anvilTest } from "../helpers/anvil.ts";

const exec = promisify(execFile);

anvilTest(
  "Forge scripts resume partial uploads and link the collection",
  async ({ deploy, owner, url, wait }) => {
    const font = await deploy("BiscuitFont", [owner]);
    const mnemonic = await deploy("Mnemonic", [owner]);
    const chunks = JSON.parse(
      await readFile("assets/fonts/caveat/Caveat-Bold.subset.chunks.json", "utf8"),
    );
    await wait(font.write.addLetters([chunks.chunks[0]]));
    const dir = await mkdtemp(join(tmpdir(), "biscuit-script-"));

    // Only the two small upload steps are sent to this disposable Anvil node.
    // The combined script simulates the remaining 2,038 registrations and locks.
    async function run(script: string, broadcast = false) {
      const args = [
        "script",
        `script/${script}.s.sol:${script}`,
        "--json",
        "--rpc-url",
        url,
        "--sender",
        owner,
      ];
      if (broadcast) args.push("--unlocked", "--broadcast");
      const { stdout } = await exec("forge", args, {
        maxBuffer: 32 * 1024 * 1024,
        timeout: 45_000,
        env: {
          ...process.env,
          FOUNDRY_OUT: join(dir, "out"),
          FOUNDRY_CACHE_PATH: join(dir, "cache"),
          FOUNDRY_BROADCAST: join(dir, "broadcast"),
          BISCUIT_FONT_ADDRESS: font.address,
          BISCUIT_MNEMONIC_ADDRESS: mnemonic.address,
          BISCUIT_LETTERS_PATH: "assets/fonts/caveat/Caveat-Bold.subset.chunks.json",
          BISCUIT_DIGITS_PATH: "assets/fonts/inter/Inter.subset.chunks.json",
          BISCUIT_WORDLIST_PATH: "assets/mnemonic/fake-wordlist.json",
          BISCUIT_MAX_WORDS: "5",
          BISCUIT_ROYALTY_RECEIVER: owner,
          BISCUIT_ROYALTY_BPS: "500",
        },
      });
      const result = JSON.parse(stdout.split("\n", 1)[0]);
      assert.equal(result.success, true);
      return result.returns as Record<string, { value: string }>;
    }

    try {
      await run("DeployFonts", true);
      assert.equal(await font.read.isFontDataLocked(), true);
      assert.equal(await font.read.lettersCount(), BigInt(chunks.chunks.length));
      assert.equal(
        await font.read.letters(),
        toHex(await readFile("assets/fonts/caveat/Caveat-Bold.subset.woff2")),
      );
      assert.equal(
        await font.read.digits(),
        toHex(await readFile("assets/fonts/inter/Inter.subset.woff2")),
      );

      await run("SetupWordList", true);
      assert.equal(await mnemonic.read.wordListCount(), 5);
      await run("SetupWordList", true);
      assert.equal(await mnemonic.read.wordListCount(), 10);
      assert.equal(await mnemonic.read.isSetWordListLocked(), false);
      const words = JSON.parse(await readFile("assets/mnemonic/fake-wordlist.json", "utf8"));
      for (let index = 0; index < 10; ++index) {
        assert.equal(await mnemonic.read.wordList([index]), words[index]);
      }

      const result = await run("Deploy");
      assert.equal(getAddress(result.font.value), getAddress(font.address));
      assert.equal(getAddress(result.mnemonic.value), getAddress(mnemonic.address));
      assert.ok(isAddress(result.builder.value));
      assert.ok(isAddress(result.token.value));
      assert.equal(await mnemonic.read.wordListCount(), 10);

      await wait(mnemonic.write.setWordList([0, stringToHex("different")]));
      await assert.rejects(run("SetupWordList"), /Existing word differs/);
    } finally {
      await rm(dir, { recursive: true, force: true });
    }
  },
);
