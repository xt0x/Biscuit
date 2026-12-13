import assert from "node:assert/strict";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { toHex, type Hex } from "viem";
import { anvilTest } from "../helpers/anvil.ts";

async function readFont(path: string) {
  const { chunks } = JSON.parse(await readFile(`${path}.chunks.json`, "utf8")) as {
    chunks: Hex[];
  };
  const raw = await readFile(`${path}.woff2`);
  assert.ok(chunks.length > 0);
  assert.equal(raw.subarray(0, 4).toString(), "wOF2");
  return { raw, chunks };
}

anvilTest(
  "real WOFF2 bytes survive storage, SVG embedding and tokenURI encoding",
  async ({ deploy, owner, wait }) => {
    const letters = await readFont("assets/fonts/caveat/Caveat-Bold.subset");
    const digits = await readFont("assets/fonts/inter/Inter.subset");
    const font = await deploy("BiscuitFont", [owner]);
    for (const chunk of letters.chunks) await wait(font.write.addLetters([chunk]));
    for (const chunk of digits.chunks) await wait(font.write.addDigits([chunk]));
    await wait(font.write.lockFontData());
    assert.equal(await font.read.letters(), toHex(letters.raw));
    assert.equal(await font.read.digits(), toHex(digits.raw));

    const mnemonic = await deploy("MockMnemonic", [["alpha", "beta", "gamma"]]);
    const builder = await deploy("BiscuitBuilder", [owner, font.address, mnemonic.address]);
    const seed = await builder.read.generateSeed([1n]);
    const svg = (await builder.read.svg([seed])) as string;
    assert.ok(svg.includes("@font-face"));
    assert.ok(svg.includes(">alpha</text>"));
    for (const { raw } of [letters, digits]) {
      assert.ok(svg.includes(`data:font/woff2;base64,${raw.toString("base64")}`));
    }

    const uri = (await builder.read.tokenURI([1n, seed])) as string;
    const json = JSON.parse(Buffer.from(uri.split(",")[1], "base64").toString("utf8"));
    assert.equal(json.name, "Biscuit #1");
    assert.equal(json.image, `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`);

    await mkdir("outputs", { recursive: true });
    await writeFile("outputs/biscuit-font-real.svg", svg);
    await writeFile("outputs/biscuit-font-real.json", JSON.stringify(json, null, 2));
  },
);
