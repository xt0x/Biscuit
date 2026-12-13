# Developer utilities

- `prepare-fonts.mjs` subsets the two TTF sources and writes WOFF2 files
  and chunk JSON under `assets/fonts/`.
- `forge-artifacts.mjs` reads the ABI and creation code built by Forge
  under `outputs/forge/`.
- `anvil.mjs` runs a disposable Cancun node on a loopback port. It connects
  viem clients, waits for transaction receipts and closes the node on exit.
- `render-svg.mjs` deploys the renderer harness and writes a randomized SVG
  to `outputs/biscuit.svg`. In `BISCUIT_RENDER_MODE=fake-mnemonic` it uploads
  both fonts and the full list to Anvil, then renders `outputs/fake-mnemonic.svg`
  through Mnemonic and BiscuitBuilder.
- `generate-fake-mnemonic-wordlist.mjs` replaces the tracked JSON with 2,048
  randomly sampled words. Run it only when intentionally changing the list.

Use `pnpm render` to prepare the fonts and rebuild before previewing.
See [deployment](../script/DESIGN.md) for the Forge scripts.
