/** The page opens without signal from the second time on. Only these two parts of the site: the live app has no part in it. */
export const scopeOf = (path: string) =>
  path.startsWith("/call/") ? "/call/" : /^\/next(\/|$)/.test(path) ? "/next/" : null;

export function keepOffline(path = location.pathname): void {
  const scope = scopeOf(path);
  if (!scope || !("serviceWorker" in navigator)) return;
  // After the first screen: the files it fetches shouldn't race the ones the screen needs.
  const go = () => void navigator.serviceWorker.register("/next-sw.js", { scope }).catch(() => {});
  if (document.readyState === "complete") go();
  else window.addEventListener("load", go, { once: true });
}
