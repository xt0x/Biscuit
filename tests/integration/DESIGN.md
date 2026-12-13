# Integration tests

The Solidity suites exercise the complete 2,048-word list and the lifecycle
from builder configuration through mint, reveal, render, burn and withdrawal.

`task test:integration` runs both suites, compiles the Forge artifacts and
prepares the fonts. Each TypeScript test launches its own Anvil node on a
dynamically assigned loopback port and uses viem with the compiled artifacts.

The small fixed rendering fixture checks the original SVG and JSON bytes.
Update its SHA-256 digests only after reviewing an intentional output change.
The real-font test also compares the embedded WOFF2 bytes with the prepared
files and writes the preview and decoded metadata to `outputs/`.

The deployment test broadcasts partial font and word list uploads to Anvil.
It checks that the scripts resume from matching data, reject a mismatched
word and simulate the remaining registrations and contract locks. Follow
the [deployment guide](../../script/DESIGN.md) to broadcast the entire
collection on a disposable node.
