const SIDE = 192;

/** A picture becomes a small square, on the device: the middle of it, a little higher, where a face is. A logo stays whole. */
export async function square(file: File, whole = false): Promise<string> {
  const url = URL.createObjectURL(file);
  try {
    const img = new Image();
    img.src = url;
    await img.decode();
    const side = Math[whole ? "max" : "min"](img.naturalWidth, img.naturalHeight);
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = SIDE;
    const at = canvas.getContext("2d")!;
    at.fillStyle = "#fff"; // a transparent picture gets a white ground
    at.fillRect(0, 0, SIDE, SIDE);
    at.imageSmoothingQuality = "high";
    const x = (img.naturalWidth - side) / 2;
    const y = (img.naturalHeight - side) / (whole ? 2 : 3);
    at.drawImage(img, x, y, side, side, 0, 0, SIDE, SIDE);
    return canvas.toDataURL("image/jpeg", 0.86);
  } finally {
    URL.revokeObjectURL(url);
  }
}

/** A picture from a phone, made light enough to keep: as wide as a screen needs, and no wider. */
export async function light(file: File, side = 1600): Promise<File> {
  const url = URL.createObjectURL(file);
  try {
    const img = new Image();
    img.src = url;
    await img.decode();
    const by = Math.min(1, side / Math.max(img.naturalWidth, img.naturalHeight));
    const canvas = document.createElement("canvas");
    canvas.width = Math.round(img.naturalWidth * by);
    canvas.height = Math.round(img.naturalHeight * by);
    const at = canvas.getContext("2d")!;
    at.fillStyle = "#fff";
    at.fillRect(0, 0, canvas.width, canvas.height);
    at.imageSmoothingQuality = "high";
    at.drawImage(img, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise<Blob | null>((go) => canvas.toBlob(go, "image/jpeg", 0.86));
    if (!blob) throw new Error("no picture");
    const name = `${file.name.replace(/\.[^.]+$/, "") || "photo"}.jpg`;
    return new File([blob], name, { type: "image/jpeg", lastModified: file.lastModified });
  } finally {
    URL.revokeObjectURL(url);
  }
}
