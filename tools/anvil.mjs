import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { createPublicClient, createWalletClient, getContract, http } from "viem";
import { foundry } from "viem/chains";
import { loadArtifact } from "./forge-artifacts.mjs";

// Let the OS allocate the port. Never fall back to a user-supplied RPC endpoint.
function listeningUrl(child) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("Anvil startup timed out")), 15_000);
    const lines = createInterface({ input: child.stdout });
    child.once("error", reject);
    child.once("close", (code) => {
      clearTimeout(timer);
      reject(new Error(`Anvil stopped before startup (exit ${code})`));
    });
    lines.on("line", (line) => {
      const match = /^Listening on (127\.0\.0\.1:\d+)$/.exec(line.trim());
      if (match) {
        clearTimeout(timer);
        resolve(`http://${match[1]}`);
      }
    });
  });
}

async function connect(url) {
  const options = { chain: foundry, transport: http(url), pollingInterval: 25 };
  const publicClient = createPublicClient(options);
  const [owner] = await createWalletClient(options).getAddresses();
  const wallet = createWalletClient({ ...options, account: owner });

  /** @param {Promise<import("viem").Hash>} transaction */
  async function wait(transaction) {
    const hash = await transaction;
    const receipt = await publicClient.waitForTransactionReceipt({ hash, timeout: 30_000 });
    if (receipt.status !== "success") throw new Error(`Transaction reverted (${hash})`);
    return receipt;
  }

  /** @param {string} name @param {readonly unknown[]} args */
  async function deploy(name, args = []) {
    const artifact = await loadArtifact(name);
    const receipt = await wait(wallet.deployContract({ ...artifact, args }));
    if (!receipt.contractAddress) throw new Error(`Missing address for ${name}`);
    return getContract({
      address: receipt.contractAddress,
      abi: artifact.abi,
      client: { public: publicClient, wallet },
    });
  }

  return { url, owner, publicClient, deploy, wait };
}

/**
 * @template T
 * @param {(context: Awaited<ReturnType<typeof connect>>) => Promise<T>} run
 */
export async function withAnvil(run) {
  const child = spawn(
    "anvil",
    ["--host", "127.0.0.1", "--port", "0", "--hardfork", "cancun", "--color", "never"],
    { stdio: ["ignore", "pipe", "inherit"] },
  );
  const closed = new Promise((resolve) => child.once("close", resolve));
  const stop = () => child.kill("SIGTERM");
  process.once("exit", stop);
  try {
    const url = await listeningUrl(child);
    return await run(await connect(url));
  } finally {
    process.off("exit", stop);
    stop();
    await closed;
  }
}
