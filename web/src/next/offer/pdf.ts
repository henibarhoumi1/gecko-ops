// The older-browsers build: a lead's phone may read the links of a document too, and it isn't always a new phone.
import {
  GlobalWorkerOptions,
  getDocument,
  type PDFPageProxy,
} from "pdfjs-dist/legacy/build/pdf.mjs";
import worker from "pdfjs-dist/legacy/build/pdf.worker.min.mjs?url";
import { opens, type Link, type Page } from "./links";

GlobalWorkerOptions.workerSrc = worker;
const WIDE = 2000; // sharp in full view on a good screen

/** Where a page can be pressed, and what it opens. In parts of the page, so it fits whatever size the page is shown at. */
async function linksOn(page: PDFPageProxy): Promise<Link[]> {
  const own = page.getViewport({ scale: 1 });
  const part = (n: number, of: number) => Math.round(Math.min(1, Math.max(0, n / of)) * 1e4) / 1e4;
  const notes = (await page.getAnnotations()) as {
    subtype: string;
    url?: string;
    rect: number[];
  }[];
  return notes.flatMap(({ subtype, url, rect }) => {
    if (subtype !== "Link" || !url || !opens(url)) return [];
    const [ax, ay, bx, by] = rect as [number, number, number, number];
    const [x1, y1] = own.convertToViewportPoint(ax, ay) as [number, number];
    const [x2, y2] = own.convertToViewportPoint(bx, by) as [number, number];
    const x = part(Math.min(x1, x2), own.width);
    const y = part(Math.min(y1, y2), own.height);
    const w = part(Math.max(x1, x2), own.width) - x;
    const h = part(Math.max(y1, y2), own.height) - y;
    return w > 0 && h > 0 ? [{ x, y, w, h, url }] : [];
  });
}
/** The links of a document that went out before its links were kept with its pages. */
export async function linksIn(file: string): Promise<Link[][]> {
  const task = getDocument({ url: file });
  try {
    const doc = await task.promise;
    const all: Link[][] = [];
    for (let n = 1; n <= doc.numPages; n++) all.push(await linksOn(await doc.getPage(n)));
    return all;
  } finally {
    void task.destroy();
  }
}

/**
 * Turns a PDF into one picture a page, on this computer. Phones show pictures at once and all of them; what they do with a PDF
 * inside a page is another story. The document itself goes along, for whoever wants to keep it.
 */
export async function pictures(
  file: File,
  each: (page: number, of: number, picture: Blob, size: Page) => Promise<void>,
): Promise<Page[]> {
  const task = getDocument({ data: await file.arrayBuffer() });
  try {
    const doc = await task.promise;
    const sizes: Page[] = [];
    for (let n = 1; n <= doc.numPages; n++) {
      const page = await doc.getPage(n);
      const own = page.getViewport({ scale: 1 });
      const viewport = page.getViewport({ scale: WIDE / own.width });
      const canvas = document.createElement("canvas");
      canvas.width = Math.round(viewport.width);
      canvas.height = Math.round(viewport.height);
      await page.render({ canvas, viewport }).promise;
      const size = { w: canvas.width, h: canvas.height, links: await linksOn(page) };
      sizes.push(size);
      await each(n, doc.numPages, await picture(canvas), size);
      canvas.width = 0; // gives the memory back before the next one
      page.cleanup();
    }
    return sizes;
  } finally {
    void task.destroy();
  }
}
async function picture(canvas: HTMLCanvasElement): Promise<Blob> {
  const as = (type: string, q: number) =>
    new Promise<Blob | null>((go) => canvas.toBlob(go, type, q));
  // A browser that can't write WebP answers with something else.
  const small = await as("image/webp", 0.86);
  if (small?.type === "image/webp") return small;
  return (await as("image/jpeg", 0.88))!;
}
