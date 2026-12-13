# Contract test harnesses

These contracts expose internal Solidity libraries for Forge and the Anvil
rendering tests. The preview tool also deploys BiscuitRendererHarness from
the regular Forge build. Keep each wrapper small and deterministic.

MnemonicHarness can change the registration count for boundary tests.
The integration suite checks the complete word list with the real Mnemonic
contract. Test doubles live in `tests/mocks/`.
