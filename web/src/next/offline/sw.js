// Opens the app without signal. The build writes this file out as /next-sw.js with the list of the app's own files (vite.config.ts).
//
// It keeps the page and the files it is made of, and nothing else: no answer of the server, no video, nobody's data. With signal,
// the page always comes from the network, so a new version is there at once. A new version of this file waits until no page of the
// old one is open: a page that is on set keeps every file it was opened with.
const FILES = __FILES__;
const PAGE = "/next/";
// Each part of the site (the team's app, the crew's link) has its own shelf, and only ever clears its own.
const MINE = `gecko-next:${new URL(self.registration.scope).pathname}:`;
const SHELF = `${MINE}${__VERSION__}`;

/**
 * While a new version goes out, a file that isn't there yet is answered with the app's page, and a 200. Kept under the file's name
 * it would break that page of the app for good.
 */
const real = (r) => r.ok && !/text\/html/.test(r.headers.get("content-type") ?? "");

self.addEventListener("install", (e) => {
  e.waitUntil(
    caches.open(SHELF).then(async (shelf) => {
      const page = await fetch(PAGE, { cache: "reload" });
      if (!page.ok || page.redirected) throw new Error("no page");
      await shelf.put(PAGE, page);
      await Promise.all(
        FILES.map(async (f) => {
          const got = await fetch(f, { cache: "reload" });
          if (!real(got)) throw new Error(`no ${f}`);
          await shelf.put(f, got);
        }),
      );
    }),
  );
});

self.addEventListener("activate", (e) => {
  e.waitUntil(
    caches
      .keys()
      .then((all) =>
        Promise.all(
          all.filter((k) => k.startsWith(MINE) && k !== SHELF).map((k) => caches.delete(k)),
        ),
      ),
  );
});

/** The network, or what is kept if it takes too long to answer: one bar of signal is no signal. */
async function page(request) {
  const kept = () => caches.open(SHELF).then((s) => s.match(PAGE, { ignoreVary: true }));
  const slow = new Promise((go) => setTimeout(go, 4000));
  const net = fetch(request);
  net.catch(() => {});
  try {
    const first = await Promise.race([net, slow.then(kept)]);
    return first ?? (await net);
  } catch (e) {
    const copy = await kept();
    if (copy) return copy;
    throw e;
  }
}
/** A file's name changes when the file does, so a kept one is always the right one. */
async function file(request) {
  const shelf = await caches.open(SHELF);
  const had = await shelf.match(request, { ignoreVary: true });
  if (had && real(had)) return had;
  const got = await fetch(request);
  if (real(got)) await shelf.put(request, got.clone());
  return got;
}

self.addEventListener("fetch", (e) => {
  const { request } = e;
  const url = new URL(request.url);
  if (request.method !== "GET" || url.origin !== self.location.origin) return;
  if (request.mode === "navigate") return e.respondWith(page(request));
  if (/^\/(assets|fonts)\//.test(url.pathname) && !request.headers.has("range"))
    e.respondWith(file(request));
});
