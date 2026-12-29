/** The address of a proposal: the brand's name, so it reads well, and six letters nobody can guess. */
export function codeFor(brand: string, many = 6): string {
  const name =
    brand
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, "-")
      .replace(/^-+|-+$/g, "")
      .slice(0, 50)
      .replace(/-+$/, "") || "gecko";
  // No letter that looks like another one: somebody may have to read it aloud.
  const letters = "abcdefghjkmnpqrstuvwxyz23456789";
  const end = [...crypto.getRandomValues(new Uint32Array(many))]
    .map((n) => letters[n % letters.length])
    .join("");
  return `${name}-${end}`;
}
export const offerPath = (code: string) => `/for/${code}`;
/** A delivery's address ends in ten letters, a proposal's in six. */
export const isDelivery = (code: string) => /-[a-z0-9]{10}$/.test(code);
export const codeIn = (path: string) => /^\/for\/([a-z0-9-]{8,80})\/?$/.exec(path)?.[1] ?? null;

/** "Brookie x Gecko - Collaboration proposal.pdf" says whose it is, and what it is. */
export function readName(file: string): { brand: string; title: string } {
  const name = file
    .replace(/\.pdf$/i, "")
    .replace(/_/g, " ")
    .trim();
  const [head = "", ...rest] = name.split(/\s+[-–—]\s+/);
  const title = rest.join(", ").trim();
  const before = /^(.+?)\s+x\s+gecko\b/i.exec(head)?.[1];
  const after = /^gecko\s+x\s+(.+)$/i.exec(head)?.[1];
  if (before || after) return { brand: (before ?? after)!.trim(), title };
  if (/^gecko\b/i.test(head)) return { brand: rest.at(-1)?.trim() ?? "", title: "" };
  return { brand: title ? head.trim() : "", title };
}

/** Small jobs pay in full to book, the others half (Heni, 21 December 2026). A first guess: he can write another one. */
export const usualDeposit = (price: number) => (price <= 1290 ? price : Math.ceil(price / 2));

export const dinars = (n: number, lang: "fr" | "en") =>
  `${new Intl.NumberFormat(lang === "fr" ? "fr-FR" : "en-GB", { maximumFractionDigits: 3 }).format(n)} DT`;

/** This device's own key to a proposal it said yes to. It opens the month later, and it never leaves the device. */
const KEY = "gecko-offer-";
export function keyFor(code: string): string | null {
  try {
    return localStorage.getItem(KEY + code);
  } catch {
    return null;
  }
}
export function keepKey(code: string, secret: string): void {
  try {
    localStorage.setItem(KEY + code, secret);
  } catch {
    // Private browsing: the yes still counts, and Gecko can send a link when the month opens.
  }
}
