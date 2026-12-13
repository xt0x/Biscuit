# Contracts Design

## Purpose

This directory contains the on-chain system for the Biscuit NFT. It provides:

- An ERC-721A token contract with mint/burn controls.
- Blind-mint entropy commitment and deterministic seed reveal per token.
- SVG rendering and JSON metadata generation entirely on-chain.
- Font and mnemonic wordlist storage optimized for gas.

## Core Components

- `BiscuitToken.sol`
  - ERC721A token with max supply and fixed mint price.
  - Commits collection entropy before mint and derives seeds only after reveal.
  - Delegates metadata/SVG rendering to the builder.
  - Owner-controlled mint/burn toggles and royalty settings.
- `BiscuitBuilder.sol`
  - Holds references to `BiscuitFont` and `Mnemonic`.
  - Generates token seeds and assembles SVG/metadata via libraries.
  - Supports locking font/mnemonic references to prevent changes.
- `BiscuitFont.sol`
  - Stores font data in SSTORE2-backed pages for letters and digits.
  - Concatenates pages on read to serve woff2 payloads.
  - Permanently locks uploaded payloads before the builder reference is locked.
- `Mnemonic.sol`
  - Stores a BIP-39 wordlist and exposes mnemonic generation.
  - Locks wordlist when complete to prevent mutation.

## Libraries and Interfaces

- `libraries/BiscuitRenderer.sol`
  - Pure SVG generator for the 4x6 mnemonic grid.
- `libraries/BiscuitMetadata.sol`
  - Builds base64 JSON metadata with SVG image and attributes.
- `libraries/BIP39.sol`, `libraries/BIP39Storage.sol`
  - Wordlist storage and mnemonic derivation.
- `libraries/SSTORE2.sol`, `libraries/Memory.sol`
  - Optimized storage and memory copy utilities.
- `interfaces/*`
  - Narrow interfaces to avoid coupling and simplify testing.

## Data Flow

1. The owner locks the builder and a domain-separated entropy commitment.
2. `BiscuitToken.safeMint` assigns token IDs without exposing their seeds.
3. After minting stops, the committed entropy is revealed and minting cannot resume.
4. `BiscuitToken.tokenURI` derives the token seed and calls `BiscuitBuilder.tokenURI`.
5. `BiscuitBuilder` pulls font/mnemonic data and renders SVG + metadata.
6. `BiscuitMetadata` base64-encodes the SVG and JSON response.

## Invariants and Controls

- `MAX_SUPPLY` and `PRICE` are constants enforced at mint time.
- Minting and burning are gated by owner toggles.
- Font payloads must be locked before the builder can lock its font reference.
- The unique 2048-word list must be locked before the builder can lock its mnemonic reference.
- Both builder dependencies must be locked before the token can lock its builder reference.
- Minting requires a locked entropy commitment and seeds remain unavailable until reveal.
- Revealing collection entropy permanently prevents minting from restarting.

## Security Considerations

- Minting uses `ReentrancyGuard` for ETH safety.
- Rendering is pure/read-only and does not mutate state.
- External calls are limited to known contracts and libraries.

## Extending

- Keep SVG rendering in libraries to avoid contract bloat.
- New traits or visual elements should be added in `BiscuitRenderer` and
  surfaced through `BiscuitMetadata` attributes.
