/** The shelf of the proposals' files in the made-up studio: the browser's own cache, so another tab finds them too. */
export const SHELF = "gecko-next-try-files";
const here = new Map<string, Blob>(); // where there is no such cache: the robots
const at = (path: string) => `/${SHELF}/${path}`;

export async function put(path: string, file: Blob): Promise<void> {
  here.set(path, file);
  if (typeof caches === "undefined") return;
  await (await caches.open(SHELF)).put(at(path), new Response(file));
}
export async function drop(path: string): Promise<void> {
  here.delete(path);
  if (typeof caches !== "undefined") await (await caches.open(SHELF)).delete(at(path));
}
export async function read(path: string): Promise<string> {
  const kept =
    here.get(path) ??
    (typeof caches === "undefined"
      ? undefined
      : await (await (await caches.open(SHELF)).match(at(path)))?.blob());
  return kept && typeof URL.createObjectURL === "function" ? URL.createObjectURL(kept) : at(path);
}
