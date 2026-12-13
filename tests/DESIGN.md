# Test design

Run the full suite with `task test`. Forge runs the Solidity tests and
Node runs the TypeScript tests against isolated Anvil processes. Run
`task test:unit`, `task test:fuzz`, `task test:invariant` or
`task test:integration` to focus on one group.

- `unit/` checks contract behavior, event data and revert reasons.
- `fuzz/` varies inputs across seeds, word counts, font pages and mint batches.
- `invariant/` checks sequences of operations against independent state in handlers.
- `integration/` checks the contract stack and the SVG and JSON outputs.
- `helpers/`, `harnesses/` and `mocks/` contain reusable fixtures and test doubles.

Use `forge test` for Solidity alone or `pnpm test:node` for Anvil alone.
All tests run locally without a public RPC endpoint. The default profile
runs 256 cases per fuzz test and 64 invariant runs of 64 calls each.
`task check` raises those limits to 1,024 cases and 128 runs of 128 calls.

`task snapshot` records gas for deterministic unit tests under the
`production` profile. Run it only when the expected gas usage changes.
`task check` compares against the committed snapshot without updating it.
