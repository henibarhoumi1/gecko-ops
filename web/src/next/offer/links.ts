export interface Link {
  /** Where it is, in parts of the page: 0 to 1. */
  x: number;
  y: number;
  w: number;
  h: number;
  url: string;
}
export interface Page {
  w: number;
  h: number;
  /** Missing on a proposal made before links were kept. */
  links?: Link[];
}
/** A page on the web, an email or a phone number. Nothing else that a document may hold is opened. */
export function opens(url: string): boolean {
  try {
    return ["https:", "http:", "mailto:", "tel:"].includes(new URL(url).protocol);
  } catch {
    return false;
  }
}
/** "instagram.com", "+216 20 000 000": what somebody who can't see the page hears. */
export function where(url: string): string {
  const u = new URL(url);
  return u.hostname.replace(/^www\./, "") || decodeURIComponent(u.pathname);
}
