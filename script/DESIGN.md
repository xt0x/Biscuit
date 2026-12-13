# Deployment

Run `pnpm fonts:prepare` before using the scripts. The caller owns the new
contracts. Each command simulates the transactions unless you supply
`--broadcast`. The pnpm commands select the `production` profile and
compile the scripts in `outputs/forge-script/` without reusing test artifacts.

| Command                 | Scope                                                                        |
| ----------------------- | ---------------------------------------------------------------------------- |
| `pnpm fonts:deploy`     | Upload both font families and lock the data.                                 |
| `pnpm words:setup`      | Register the next batch of words and lock the completed list.                |
| `pnpm contracts:deploy` | Finish both assets, deploy the builder and token, and lock their references. |

## Local rehearsal

Start a disposable node in a separate terminal.

```sh
anvil --hardfork cancun
```

Run the following commands from the project root. The sender below is the
first standard local Anvil account. Use it only on the disposable node.

```sh
export RPC=http://127.0.0.1:8545
export SENDER=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
pnpm fonts:prepare
pnpm contracts:deploy --rpc-url "$RPC" --sender "$SENDER"
pnpm contracts:deploy --rpc-url "$RPC" --sender "$SENDER" --unlocked --broadcast
```

A fresh deployment sends one transaction per word and can take several
minutes. Keep the node running to inspect the resulting addresses. Retrieve
the token address from the script output or the `returns.token.value` field of
`broadcast/Deploy.s.sol/31337/run-latest.json`.

```sh
TOKEN=$(node -p 'require("./broadcast/Deploy.s.sol/31337/run-latest.json").returns.token.value')
cast call "$TOKEN" 'isBuilderLocked()(bool)' --rpc-url "$RPC"
cast call "$TOKEN" 'isMintActive()(bool)' --rpc-url "$RPC"
```

Expect a locked builder and an inactive sale. The owner must separately
configure and lock a commitment bound to the deployed token and chain
before activating minting. Keep the preimage private until minting stops.

## Partial uploads

- `BISCUIT_FONT_ADDRESS` and `BISCUIT_MNEMONIC_ADDRESS` reuse existing assets.
  Without these settings the scripts deploy new contracts.
- `BISCUIT_LETTERS_PATH` and `BISCUIT_DIGITS_PATH` select chunk JSON files.
  The defaults come from `pnpm fonts:prepare`.
- `BISCUIT_WORDLIST_PATH` selects a JSON array of 2,048 words. It defaults
  to `assets/mnemonic/fake-wordlist.json`. Keep input files under `assets/`.
- `BISCUIT_MAX_WORDS` limits additions per `pnpm words:setup` invocation.
  Reuse the resulting mnemonic address for subsequent batches.
- `BISCUIT_ROYALTY_RECEIVER` defaults to the sender. The default fee is
  500 basis points. Set `BISCUIT_ROYALTY_BPS` to a value from 0 to 1,000.

Existing entries must match a contiguous prefix of the chosen inputs.
The scripts check that prefix before adding missing pages or words.
The full deployment always finishes the word list and creates a new
builder and token. For an interrupted broadcast, inspect the saved
transactions before using Forge's `--resume` with the same sender and chain.
