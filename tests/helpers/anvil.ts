import { test } from "node:test";
import { withAnvil } from "../../tools/anvil.mjs";

export function anvilTest(name: string, run: Parameters<typeof withAnvil<void>>[0]) {
  test(name, { timeout: 60_000 }, () => withAnvil(run));
}
