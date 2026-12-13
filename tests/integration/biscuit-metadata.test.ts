import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { hexToString, stringToHex, type Hex } from "viem";
import { anvilTest } from "../helpers/anvil.ts";

const digest = (data: string) => createHash("sha256").update(data).digest("hex");

anvilTest(
  "attributes contain supplied words, placeholders and the word count",
  async ({ deploy }) => {
    const metadata = await deploy("BiscuitMetadataHarness");
    const trait = hexToString((await metadata.read.trait(["FOO", "bar"])) as Hex);
    assert.equal(trait, '{"trait_type": "FOO","value": "bar"}');
    const raw = hexToString((await metadata.read.attributes([["alpha", "beta"]])) as Hex);
    const attributes = JSON.parse(`[${raw}]`);
    assert.equal(attributes.length, 25);
    assert.deepEqual(attributes[0], { trait_type: "ONE", value: "alpha" });
    assert.deepEqual(attributes[1], { trait_type: "TWO", value: "beta" });
    assert.deepEqual(attributes[2], { trait_type: "THREE", value: "N/A" });
    assert.deepEqual(attributes[24], { trait_type: "WORDS", value: "2" });
  },
);

anvilTest("tokenURI and image reproduce the original SVG and JSON bytes", async ({ deploy }) => {
  const renderer = await deploy("BiscuitRendererHarness");
  const metadata = await deploy("BiscuitMetadataHarness");
  const input = [stringToHex("QUJD"), stringToHex("REVG"), ["alpha", "beta", "gamma"]];
  const svg = (await renderer.read.generateSVG(input)) as string;
  const image = (await metadata.read.generateSVGImage(input)) as string;
  assert.equal(Buffer.from(image, "base64").toString("utf8"), svg);

  const uri = (await metadata.read.tokenURI([7n, ...input])) as string;
  const [prefix, encoded] = uri.split(",");
  assert.equal(prefix, "data:application/json;base64");
  const raw = Buffer.from(encoded, "base64").toString("utf8");
  const json = JSON.parse(raw);
  assert.equal(json.name, "Biscuit #7");
  assert.equal(json.image, `data:image/svg+xml;base64,${image}`);
  assert.equal(json.attributes.length, 25);
  assert.equal(json.attributes[24].value, "3");

  // Fixed inputs from the pre-migration build at 5b5de49, independent of font tooling.
  assert.equal(digest(svg), "28d23761db1c4200a1ee05cc8b41a861c4479efc2dd32fcdccd40155fc487e67");
  assert.equal(digest(raw), "349148ba6335b762037d1dfb505e7339bec34deee077da049a01281e5244d4dc");
});
