# Test design

Run the full suite with `pnpm test`. Forge runs the Solidity tests and
Node runs the TypeScript tests against isolated Anvil processes.

- `unit/` checks contract behavior, event data and revert reasons.
- `fuzz/` varies inputs across seeds, word counts, font pages and mint batches.
- `invariant/` checks sequences of operations against independent state in handlers.
- `integration/` checks the contract stack and the SVG and JSON outputs.
- `helpers/`, `harnesses/` and `mocks/` contain reusable fixtures and test doubles.

Use `pnpm test:solidity` for Forge or `pnpm test:node` for Anvil.
All tests run locally without a public RPC endpoint.
