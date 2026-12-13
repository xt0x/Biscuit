# Test Design

## Purpose

Tests validate the on-chain components and supporting libraries. Coverage is
split between contract unit tests and broader integration checks.

## Layout

- `tests/unit/` and `tests/fuzz/` contain Forge tests.
- `tests/harnesses/` exposes internal APIs for Forge.
- Root `tests/` files focus on unit-level behavior for each contract or library.
- `tests/integration/` contains end-to-end scenarios that exercise deployment
  and cross-contract interactions.

## Current Test Areas

- `biscuit-token.test.ts`
  - Blind mint/reveal, burn flows, royalties, and metadata delegation.
- `biscuit-builder.test.ts`
  - Seed handling, SVG/metadata generation, and lock behavior.
- `biscuit-font.test.ts`
  - Chunk storage, concatenation, and edge cases.
- `mnemonic.test.ts` and `bip39*.test.ts`
  - Wordlist management, mnemonic generation, and validation.
- `biscuit-renderer.test.ts` and `biscuit-metadata.test.ts`
  - SVG output shape, attribute generation, and data URI formatting.
- `utils.test.ts`
  - Supporting helper behaviors.

## Execution

- Run all tests: `pnpm test`
- Solidity-focused: `pnpm test:solidity`
- Node-focused: `pnpm test:node`

## Principles

- Tests use local EVMs and do not depend on public RPC endpoints.
- Rendering tests should assert stable structural output rather than brittle
  string matches when possible.
- Integration tests should validate that the full pipeline
  (seed -> SVG -> metadata) works end to end.
