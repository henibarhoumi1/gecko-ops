export interface Facts {
  w: number;
  h: number;
  seconds: number;
  /** A picture out of the video, light. */
  still: Blob | null;
}

const WIDE = 540;

/** Opens a video on this computer, before it goes anywhere. Nothing if a browser can't play it. */
export function readVideo(file: File): Promise<Facts | null> {
  return new Promise((done) => {
    const v = document.createElement("video");
    const url = URL.createObjectURL(file);
    let known: Omit<Facts, "still"> | null = null;
    const end = (still: Blob | null) => {
      clearTimeout(late);
      v.removeAttribute("src");
      URL.revokeObjectURL(url);
      done(known && { ...known, still });
    };
    // A picture that takes too long is left out: the video itself is what matters.
    const late = setTimeout(() => end(null), 15_000);
    v.muted = true;
    v.playsInline = true;
    v.preload = "auto";
    v.onerror = () => end(null);
    v.onloadeddata = () => {
      if (!v.videoWidth) return end(null); // sound and no picture: a format this browser doesn't know
      const seconds = Number.isFinite(v.duration) ? Math.round(v.duration * 100) / 100 : 0;
      known = { w: v.videoWidth, h: v.videoHeight, seconds };
      v.currentTime = Math.min(1, seconds / 2);
    };
    v.onseeked = () => {
      const c = document.createElement("canvas");
      c.width = Math.min(WIDE, v.videoWidth);
      c.height = Math.round((c.width * v.videoHeight) / v.videoWidth);
      const pen = c.getContext("2d");
      if (!pen) return end(null);
      try {
        pen.drawImage(v, 0, 0, c.width, c.height);
        c.toBlob((b) => end(b), "image/jpeg", 0.8);
      } catch {
        end(null);
      }
    };
    v.src = url;
  });
}
export async function readPicture(file: File): Promise<Facts | null> {
  try {
    const p = await createImageBitmap(file);
    const { width: w, height: h } = p;
    p.close();
    return { w, h, seconds: 0, still: null };
  } catch {
    return null;
  }
}
