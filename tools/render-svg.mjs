import { withAnvil } from "./anvil.mjs";
import { stringToHex, toHex } from "viem";
import { mkdir, writeFile, readFile } from "node:fs/promises";
import { dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { randomBytes, randomInt } from "node:crypto";

const LETTERS_WOFF2 = new URL("../assets/fonts/caveat/Caveat-Bold.subset.woff2", import.meta.url);
const DIGITS_WOFF2 = new URL("../assets/fonts/inter/Inter.subset.woff2", import.meta.url);
const WORDLIST_PATH = new URL("../assets/mnemonic/fake-wordlist.json", import.meta.url);
const LETTERS_CHUNKS_PATH = new URL(
  "../assets/fonts/caveat/Caveat-Bold.subset.chunks.json",
  import.meta.url,
);
const DIGITS_CHUNKS_PATH = new URL(
  "../assets/fonts/inter/Inter.subset.chunks.json",
  import.meta.url,
);

const loadBase64 = async (path, label) => {
  let raw;
  try {
    raw = await readFile(path);
  } catch (err) {
    throw new Error(`${label} font missing. Run "pnpm fonts:prepare" to generate woff2 files.`, {
      cause: err,
    });
  }
  return raw.toString("base64");
};

const loadWordlist = async ({ exactLength, minLength }) => {
  const raw = await readFile(WORDLIST_PATH, "utf8");
  const list = JSON.parse(raw);
  if (!Array.isArray(list)) {
    throw new Error("fake-wordlist.json must be an array");
  }

  if (exactLength !== undefined && list.length !== exactLength) {
    throw new Error(`fake-wordlist.json must have ${exactLength} entries (got ${list.length})`);
  }

  if (minLength !== undefined && list.length < minLength) {
    throw new Error(
      `fake-wordlist.json must have at least ${minLength} entries (got ${list.length})`,
    );
  }

  return list.map((word, idx) => {
    if (typeof word !== "string" || word.length === 0) {
      throw new Error(`Invalid word at index ${idx}`);
    }
    return word;
  });
};

const loadChunks = async (path, label) => {
  let raw;
  try {
    raw = await readFile(path, "utf8");
  } catch (err) {
    throw new Error(
      `${label} chunks not found. Run "pnpm fonts:prepare" to generate woff2 chunks.`,
      { cause: err },
    );
  }
  const json = JSON.parse(raw);
  if (!Array.isArray(json.chunks) || json.chunks.length === 0) {
    throw new Error(`${label} chunks missing or empty`);
  }
  return json.chunks;
};

const pickRandomWords = (words, count) => {
  const selection = words.slice();
  for (let i = selection.length - 1; i > 0; i -= 1) {
    const j = randomInt(i + 1);
    [selection[i], selection[j]] = [selection[j], selection[i]];
  }
  return selection.slice(0, count);
};

const writeSvg = async (outUrl, svg) => {
  const outPath = fileURLToPath(outUrl);
  await mkdir(dirname(outPath), { recursive: true });
  await writeFile(outPath, svg, "utf8");
  return outPath;
};

const renderSimpleSvg = async ({ deploy }) => {
  const renderer = await deploy("BiscuitRendererHarness");

  const letters = stringToHex(await loadBase64(LETTERS_WOFF2, "Letters"));
  const digits = stringToHex(await loadBase64(DIGITS_WOFF2, "Digits"));
  const wordCount = (randomInt(8) + 1) * 3;
  const mnemonic = pickRandomWords(await loadWordlist({ minLength: 24 }), wordCount);

  const svg = await renderer.read.generateSVG([letters, digits, mnemonic]);
  const outPath = await writeSvg(new URL("../outputs/biscuit.svg", import.meta.url), svg);
  console.log(outPath);
};

const renderFakeMnemonicSvg = async ({ deploy, owner, wait }) => {
  const wordlist = await loadWordlist({ exactLength: 2048 });
  const lettersChunks = await loadChunks(LETTERS_CHUNKS_PATH, "Letters");
  const digitsChunks = await loadChunks(DIGITS_CHUNKS_PATH, "Digits");

  const mnemonic = await deploy("Mnemonic", [owner]);
  for (const [index, word] of wordlist.entries()) {
    await wait(mnemonic.write.setWordList([index, stringToHex(word)]));
    if ((index + 1) % 256 === 0) console.log(`Wordlist ${index + 1}/${wordlist.length}`);
  }
  await wait(mnemonic.write.lockWordList());

  const font = await deploy("BiscuitFont", [owner]);
  for (const chunk of lettersChunks) await wait(font.write.addLetters([chunk]));
  for (const chunk of digitsChunks) await wait(font.write.addDigits([chunk]));
  await wait(font.write.lockFontData());

  const builder = await deploy("BiscuitBuilder", [owner, font.address, mnemonic.address]);

  const rawSeed = randomBytes(32);
  const seedWithHashed = await builder.read.generateSeedFromEntropy([1n, toHex(rawSeed)]);

  const svg = await builder.read.svg([seedWithHashed]);
  const outPath = await writeSvg(new URL("../outputs/fake-mnemonic.svg", import.meta.url), svg);

  const words = await mnemonic.read.generateMnemonic([
    seedWithHashed.mnemonicStrength,
    seedWithHashed.mnemonicSeed,
  ]);

  console.log(`Seed (raw): 0x${rawSeed.toString("hex")}`);
  console.log(`Derived seed: ${seedWithHashed.mnemonicSeed}`);
  console.log(`Strength: ${seedWithHashed.mnemonicStrength}`);
  console.log(`Mnemonic (${words.length} words): ${words.join(" ")}`);
  console.log(outPath);
};

const main = async () => {
  if (process.env.BISCUIT_RENDER_MODE === "fake-mnemonic") {
    await withAnvil(renderFakeMnemonicSvg);
  } else {
    await withAnvil(renderSimpleSvg);
  }
};

main().catch((err) => {
  console.error(err instanceof Error ? err.message : err);
  process.exit(1);
});
