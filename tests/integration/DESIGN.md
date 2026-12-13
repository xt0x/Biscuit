# Integration tests

The Solidity suites exercise the complete 2,048-word list and the lifecycle
from builder configuration through mint, reveal, render, burn and withdrawal.

Each TypeScript test launches its own Anvil node on a dynamically assigned
loopback port and uses viem with compiled Forge artifacts. Font preparation
is required. A failed preparation fails the suite.

The small fixed rendering fixture checks the original SVG and JSON bytes.
Update its SHA-256 digests only after reviewing an intentional output change.
The real-font test also compares the embedded WOFF2 bytes with the prepared
files and writes the preview and decoded metadata to `outputs/`.
