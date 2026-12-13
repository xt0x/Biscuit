<div align="center">
  <img src="assets/branding/biscuit-caveat-tight.light.svg#gh-light-mode-only" alt="Biscuit" width="300"/>
  <img src="assets/branding/biscuit-caveat-tight.dark.svg#gh-dark-mode-only" alt="Biscuit" width="300"/>
  <h1>Biscuit</h1>
  <p><strong>Ethereum smart contracts that generate on-chain metadata</strong></p>
  <a href="https://github.com/xt0x/Biscuit/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/xt0x/Biscuit/actions/workflows/ci.yml/badge.svg" /></a>
  <img alt="License" src="https://img.shields.io/badge/license-GPL--3.0-blue" />
  <img alt="Solidity" src="https://img.shields.io/badge/solidity-0.8.28-363636" />
  <img alt="Foundry" src="https://img.shields.io/badge/Foundry-1.10.0-303030" />
  <img alt="TypeScript" src="https://img.shields.io/badge/TypeScript-5.8.3-3178C6" />
  <img alt="Node" src="https://img.shields.io/badge/node-22.13%2B%20%7C%2024.x-339933" />
  <img alt="pnpm" src="https://img.shields.io/badge/pnpm-10.30.0-F69220" />
  <img alt="Network" src="https://img.shields.io/badge/network-sepolia-6F7FFF" />
</div>

---

## What is Biscuit?

Biscuit is an NFT collection that turns [BIP39](https://bips.dev/39/)-inspired
word sequences into on-chain SVG artwork. Each token's metadata includes
the artwork, embedded fonts and a grid of up to 24 words.

**Never use Biscuit to generate wallet recovery phrases.** The words are public
and intended for entertainment only. The authors assume no responsibility
for any losses resulting from use of this repository.

<div align="center">
  <img src="assets/branding/biscuit.svg" alt="Biscuit.svg" width="400"/>
</div>

## Quick start

Install Git, [Foundry](https://getfoundry.sh/) v1.10.0, [Task](https://taskfile.dev/)
v3.54.0 and Node.js 22.13+ (22.x) or 24.x. CI uses the Node version in
`.nvmrc`. Corepack selects pnpm 10.30.0 from `package.json`.

```sh
corepack enable
task install
task check
task render
```

Open `outputs/biscuit.svg` in a Chromium-based browser to preview the embedded
fonts. For a preview only, `./start.sh` runs `task install` and `task render`.
Local tests and previews start and stop their own Anvil nodes. They require
no `.env`, wallet or public RPC endpoint.

## Development

| Command                 | Purpose                                                                                |
| ----------------------- | -------------------------------------------------------------------------------------- |
| `task install`          | Install locked pnpm packages and the pinned `forge-std` submodule.                     |
| `task build`            | Compile contracts, scripts and tests with Forge.                                       |
| `task test`             | Run all Forge and Anvil tests.                                                         |
| `task test:unit`        | Run Solidity unit tests.                                                               |
| `task test:fuzz`        | Run randomized input tests.                                                            |
| `task test:invariant`   | Check mint, burn, reveal and word list invariants across sequences of calls.           |
| `task test:integration` | Run the Solidity integration suites and TypeScript tests with Anvil and viem.          |
| `task gas`              | Report production gas usage for unit and integration tests.                            |
| `task snapshot`         | Update `.gas-snapshot` from production unit tests. Review the diff before committing.  |
| `task render`           | Prepare fonts and write a randomized SVG preview.                                      |
| `task format`           | Format Solidity with Forge and other project files with Prettier.                      |
| `task check`            | Check production sizes, gas snapshots, lint, types, formatting and all tests as in CI. |

Forge uses Solidity 0.8.28 and Cancun. The `production` profile enables
the optimizer and IR compilation. The `ci` profile increases fuzz and invariant
runs. See [foundry.toml](foundry.toml) and the [test guide](tests/DESIGN.md).

Run `BISCUIT_RENDER_MODE=fake-mnemonic task render` to load all 2,048 words
and render through the builder. This writes `outputs/fake-mnemonic.svg`.
Integration tests also produce `outputs/biscuit-font-real.svg` and
`outputs/biscuit-font-real.json` from fixed inputs.

## Deployment

Simulate a fresh deployment locally with the production profile.

```sh
pnpm fonts:prepare
pnpm contracts:deploy
```

The script locks the fonts, word list and contract references. It leaves
minting disabled and the entropy commitment unset. See the [deployment
guide](script/DESIGN.md) for local broadcasts, partial uploads and ownership.
Optional settings are listed in [.env.example](.env.example).

## Project layout

```text
Biscuit/
├── .github/workflows/    # CI
├── assets/
│   ├── branding/         # README artwork
│   ├── fonts/            # Caveat and Inter sources and generated subsets
│   └── mnemonic/         # 2,048-word list
├── contracts/            # Token, builder, fonts and mnemonic generation
│   ├── interfaces/
│   └── libraries/        # BIP39, storage, metadata and rendering
├── lib/
│   └── forge-std/        # Pinned Git submodule
├── node_modules/         # pnpm dependencies including OpenZeppelin and ERC721A
├── script/               # Forge deployment and asset upload scripts
├── tests/
│   ├── unit/
│   ├── fuzz/
│   ├── invariant/
│   │   └── handlers/
│   ├── integration/      # Solidity and TypeScript suites
│   ├── harnesses/        # Solidity library wrappers
│   ├── helpers/          # Shared Solidity and Anvil fixtures
│   └── mocks/
├── tools/                # Font preparation, Anvil and SVG previews
├── broadcast/            # Generated deployment records
├── cache/                # Generated Forge cache
├── outputs/              # Generated SVG and JSON previews
│   ├── forge/            # Compiled contracts and tests
│   └── forge-script/     # Production deployment artifacts
├── foundry.toml
├── foundry.lock
├── package.json
├── pnpm-lock.yaml
└── Taskfile.yml
```

## Mint and reveal

```mermaid
sequenceDiagram
  actor Operator
  actor Client
  participant Fonts as Font prep
  participant Font as BiscuitFont
  participant Mnemonic as Mnemonic
  participant Builder as BiscuitBuilder
  participant Token as BiscuitToken
  participant Meta as BiscuitMetadata
  participant Renderer as BiscuitRenderer

  Operator->>Fonts: prepare font chunks
  Operator->>Font: deploy and upload chunks
  Operator->>Font: lock font data
  Operator->>Mnemonic: deploy and set wordlist
  Operator->>Mnemonic: lock complete wordlist
  Operator->>Builder: deploy with Font and Mnemonic
  Operator->>Builder: lock Font and Mnemonic
  Operator->>Token: deploy and lock Builder
  Operator->>Token: set and lock entropy commitment
  Operator->>Token: enable minting
  Client->>Token: blind mint
  Operator->>Token: stop mint and reveal entropy

  Client->>Token: tokenURI tokenId
  Token->>Builder: generateSeedFromEntropy tokenId and token entropy
  Builder-->>Token: mnemonic seed and strength
  Token->>Builder: tokenURI tokenId and revealed seed
  Builder->>Font: letters
  Font-->>Builder: letters bytes
  Builder->>Font: digits
  Font-->>Builder: digits bytes
  Builder->>Mnemonic: generateMnemonic strength and seed
  Mnemonic-->>Builder: words
  Builder->>Meta: tokenURI with SVG params
  Meta->>Renderer: generate SVG
  Renderer-->>Meta: raw SVG
  Meta-->>Builder: base64 JSON data URI
  Builder-->>Token: tokenURI data URI
  Token-->>Client: tokenURI data URI
```

Use a cryptographically random `bytes32` value for collection entropy. Reveal
it only after minting has stopped. A successful reveal permanently prevents
minting from restarting.

## License

GPL-3.0 - see [LICENSE](LICENSE).
