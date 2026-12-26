const SIDE = 192;

/** A picture becomes a small square, on the device: the middle of it, a little higher, where a face is. */
export async function square(file: File): Promise<string> {
  const url = URL.createObjectURL(file);
  try {
    const img = new Image();
    img.src = url;
    await img.decode();
    const side = Math.min(img.naturalWidth, img.naturalHeight);
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = SIDE;
    const at = canvas.getContext("2d")!;
    at.fillStyle = "#fff"; // a transparent picture gets a white ground
    at.fillRect(0, 0, SIDE, SIDE);
    at.imageSmoothingQuality = "high";
    const x = (img.naturalWidth - side) / 2;
    const y = (img.naturalHeight - side) / 3;
    at.drawImage(img, x, y, side, side, 0, 0, SIDE, SIDE);
    return canvas.toDataURL("image/jpeg", 0.86);
  } finally {
    URL.revokeObjectURL(url);
  }
}
