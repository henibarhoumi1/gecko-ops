import { lazy, type ComponentType } from "react";

const KEY = "gecko-next-again";

/**
 * A page that comes when it is opened. When a new version went out in between, the file this one asks for isn't there any more:
 * the app opens again, once, and has the new one. Nothing is lost, every press is already written down.
 */
export function got<T>(load: () => Promise<T>, open = () => location.reload()): Promise<T> {
  return load().catch((error: unknown) => {
    const last = Number(sessionStorage.getItem(KEY) ?? 0);
    if (!navigator.onLine || Date.now() - last < 60_000) throw error;
    sessionStorage.setItem(KEY, String(Date.now()));
    open();
    return new Promise<T>(() => {});
  });
}
export const part = <K extends string, P>(
  name: K,
  load: () => Promise<Record<K, ComponentType<P>>>,
) => lazy(() => got(load).then((m) => ({ default: m[name] })));
