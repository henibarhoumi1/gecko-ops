/** 32 random bytes, as text that can sit in a link. */
export function newSecret(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  let text = "";
  for (const b of bytes) text += String.fromCharCode(b);
  return btoa(text).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** What the server keeps of a secret: its fingerprint, never the secret. */
export async function fingerprint(secret: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(secret));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

/** The secret sits after the #, so it never reaches a server log. */
export const linkFor = (origin: string, secret: string, lang: string) =>
  `${origin}/next/open?l=${lang}#${secret}`;

export const isSecret = (text: string) => /^[A-Za-z0-9_-]{43}$/.test(text);
