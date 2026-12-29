import type { Store } from "../data/store";

/** Keeps a file on this device, under its own name, without leaving the page. */
export async function keepFile(store: Store, id: string, name: string): Promise<void> {
  const a = document.createElement("a");
  a.href = await store.wire.keep(id);
  a.download = name;
  a.rel = "noopener";
  document.body.append(a);
  a.click();
  a.remove();
}

/** "Maison Lumière, The first morning.mp4": what a file is called once it is somebody else's. */
export const fileName = (words: string[], file: string, n = 0): string => {
  const end = /\.[a-z0-9]{2,5}$/i.exec(file)?.[0].toLowerCase() ?? "";
  const clean = words
    .map((x) => x.replace(/[\\/:*?"<>|\n\r\t]+/g, " ").trim())
    .filter(Boolean)
    .join(", ")
    .slice(0, 150);
  return `${clean || file}${n ? ` ${n + 1}` : ""}${end}`;
};
