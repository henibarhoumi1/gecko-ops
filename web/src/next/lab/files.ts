/** The shelf of the proposals' files in the made-up studio: the browser's own cache, so another tab finds them too. */
export const SHELF = "gecko-next-try-files";
const here = new Map<string, Blob>(); // where there is no such cache: the robots
const at = (path: string) => `/${SHELF}/${path}`;

export async function put(path: string, file: Blob): Promise<void> {
  here.set(path, file);
  if (typeof caches === "undefined") return;
  await (await caches.open(SHELF)).put(at(path), new Response(file));
}
const blob = async (path: string) =>
  here.get(path) ??
  (typeof caches === "undefined"
    ? undefined
    : await (await (await caches.open(SHELF)).match(at(path)))?.blob());
/** All the parts, as one file. */
export async function join(path: string, parts: number): Promise<void> {
  const all = await Promise.all(Array.from({ length: parts }, (_, i) => blob(`${path}.${i + 1}`)));
  await put(path, new Blob(all as Blob[], { type: all[0]?.type }));
}
export async function drop(path: string): Promise<void> {
  here.delete(path);
  if (typeof caches !== "undefined") await (await caches.open(SHELF)).delete(at(path));
}
export async function read(path: string): Promise<string> {
  const kept = await blob(path);
  return kept && typeof URL.createObjectURL === "function" ? URL.createObjectURL(kept) : at(path);
}
