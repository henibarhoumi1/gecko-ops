import { GlobalWorkerOptions, getDocument } from "pdfjs-dist";
import worker from "pdfjs-dist/build/pdf.worker.min.mjs?url";

GlobalWorkerOptions.workerSrc = worker;
export interface Page {
  w: number;
  h: number;
}
const WIDE = 1600;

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
      const size = { w: canvas.width, h: canvas.height };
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
