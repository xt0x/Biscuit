import { test } from "node:test";
import { withAnvil } from "../../tools/anvil.mjs";

export function anvilTest(
  name: string,
  run: Parameters<typeof withAnvil<void>>[0],
  timeout = 60_000,
) {
  test(name, { timeout }, () => withAnvil(run));
}
