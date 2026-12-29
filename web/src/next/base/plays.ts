/** How a link can be watched without leaving the page. */
export interface Plays {
  /** frame: the site's own player. video: the file itself. */
  how: "frame" | "video";
  src: string;
  /** Whose player it is, because each has its own shape. */
  by: "instagram" | "tiktok" | "youtube" | "vimeo" | "drive" | "file";
  wide?: boolean;
}

const site = (u: URL) => u.hostname.toLowerCase().replace(/^(www|m)\./, "");

/** The player of a link, or nothing when it can only be opened where it lives. Every address is rebuilt from its number: nothing somebody typed goes into a frame. */
export function plays(url: string): Plays | null {
  let u: URL;
  try {
    u = new URL(url);
  } catch {
    return null;
  }
  if (u.protocol !== "https:" && u.protocol !== "http:") return null;
  const host = site(u);
  const path = u.pathname;
  if (host === "instagram.com") {
    const id = /^\/(?:[\w.]+\/)?(?:reels?|p|tv)\/([\w-]{5,40})\/?/.exec(path)?.[1];
    return id
      ? { how: "frame", by: "instagram", src: `https://www.instagram.com/p/${id}/embed/` }
      : null;
  }
  if (host === "tiktok.com") {
    const id = /^\/@[^/]+\/video\/(\d{5,30})/.exec(path)?.[1];
    return id
      ? { how: "frame", by: "tiktok", src: `https://www.tiktok.com/player/v1/${id}?rel=0` }
      : null;
  }
  if (host === "youtube.com" || host === "youtu.be") {
    const short = /^\/shorts\/([\w-]{11})/.exec(path)?.[1];
    const id =
      short ??
      (host === "youtu.be"
        ? /^\/([\w-]{11})/.exec(path)?.[1]
        : (/^[\w-]{11}$/.exec(u.searchParams.get("v") ?? "")?.[0] ??
          /^\/(?:embed|live)\/([\w-]{11})/.exec(path)?.[1]));
    return id
      ? {
          how: "frame",
          by: "youtube",
          src: `https://www.youtube-nocookie.com/embed/${id}?playsinline=1&rel=0`,
          wide: !short,
        }
      : null;
  }
  if (host === "vimeo.com") {
    const id = /^\/(\d{5,15})/.exec(path)?.[1];
    return id
      ? { how: "frame", by: "vimeo", src: `https://player.vimeo.com/video/${id}`, wide: true }
      : null;
  }
  if (host === "drive.google.com") {
    const id = /^\/file\/d\/([\w-]{10,100})/.exec(path)?.[1];
    return id
      ? { how: "frame", by: "drive", src: `https://drive.google.com/file/d/${id}/preview` }
      : null;
  }
  if (u.protocol === "https:" && /\.(mp4|webm|mov|m4v)$/i.test(path))
    return { how: "video", by: "file", src: u.href };
  return null;
}

/** Every link in what somebody wrote, once each. A full stop or a bracket after it isn't part of it. */
export const linksIn = (text: string): string[] => [
  ...new Set(
    (text.match(/https?:\/\/[^\s<>"]+/gi) ?? []).map((x) => x.replace(/[.,;:!?)\]}’”»]+$/, "")),
  ),
];

/** What was put in a field for a link: with or without its https, or in the middle of a shared message. */
export function linkFrom(text: string): string | null {
  const t = text.trim();
  const link = linksIn(t)[0] ?? (/^[\w-]+(\.[\w-]+)+([/?#]\S*)?$/.test(t) ? `https://${t}` : null);
  return link && URL.canParse(link) ? link : null;
}

/** "instagram.com": where a link goes, for somebody deciding to press it. */
export const goesTo = (url: string) => (URL.canParse(url) ? site(new URL(url)) : url);
