import { readFile } from "node:fs/promises";
import { isHex } from "viem";

/**
 * @param {string} name
 * @returns {Promise<{ abi: import("viem").Abi, bytecode: import("viem").Hex }>}
 */
export async function loadArtifact(name) {
  const file = new URL(`../outputs/forge/${name}.sol/${name}.json`, import.meta.url);
  const { abi, bytecode } = JSON.parse(await readFile(file, "utf8"));
  if (!Array.isArray(abi) || !isHex(bytecode?.object) || bytecode.object === "0x") {
    throw new Error(`Expected a deployable Forge artifact for ${name}. Run forge build.`);
  }
  return { abi, bytecode: bytecode.object };
}
