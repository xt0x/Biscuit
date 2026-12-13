import assert from "node:assert/strict";
import { hexToString, stringToHex, type Hex } from "viem";
import { anvilTest } from "../helpers/anvil.ts";

anvilTest("the SVG grid has four columns and six rows", async ({ deploy }) => {
  const renderer = await deploy("BiscuitRendererHarness");
  const row = hexToString((await renderer.read.generatePathRow()) as Hex);
  const column = hexToString((await renderer.read.generatePathColumn()) as Hex);

  assert.equal(row.match(/href="#path"/g)?.length, 4);
  for (const x of [0, 110, 220, 330]) assert.ok(row.includes(`x="${x}"`));
  assert.equal(column.match(/href="#row"/g)?.length, 6);
  for (const y of [2, 26, 50, 74, 98, 122]) assert.ok(column.includes(`y="${y}"`));
});

anvilTest("the artwork places the supplied words in 24 indexed slots", async ({ deploy }) => {
  const renderer = await deploy("BiscuitRendererHarness");
  const art = hexToString((await renderer.read.generateArt([["alpha", "beta"]])) as Hex);
  assert.equal(art.match(/class="index"/g)?.length, 24);
  assert.equal(art.match(/class="mnemonic"/g)?.length, 24);
  for (const text of ["1. ", "2. ", "24. ", "alpha", "beta"]) {
    assert.ok(art.includes(`>${text}</text>`));
  }
});

anvilTest("the SVG embeds both font families and the word grid", async ({ deploy }) => {
  const renderer = await deploy("BiscuitRendererHarness");
  const svg = (await renderer.read.generateSVG([
    stringToHex("QUJD"),
    stringToHex("REVG"),
    ["alpha", "beta"],
  ])) as string;
  assert.ok(svg.startsWith("<svg"));
  assert.ok(svg.includes("data:font/woff2;base64,QUJD"));
  assert.ok(svg.includes("data:font/woff2;base64,REVG"));
  assert.ok(svg.includes('class="index"'));
  assert.ok(svg.includes('class="mnemonic"'));
  assert.ok(svg.includes(">alpha</text>"));
});
