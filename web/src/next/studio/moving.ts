import type { Store } from "../data/store";
import { square, light } from "../base/photo";
import { readBlocks, type Block } from "./oldPages";

export interface Count {
  there: number;
  here: number;
}
export interface PhotoAway {
  id: string;
  kind: "person" | "place";
  pic: string | null;
  /** Its place on the private shelf of the old app. */
  shelf: string | null;
}
export interface Moving {
  people: Count;
  money: Count;
  tasks: Count;
  months: { id: string; news: number }[];
  /** Campaigns that are still only in the old app. */
  campaigns: number;
  photos: PhotoAway[];
}
export interface Moved {
  new: number;
  known: number;
  left: string[];
}
export interface OldVideo {
  id: string;
  title: string;
  versions: number;
  notes: number;
  status: "draft" | "review" | "changes" | "approved";
  /** The reel it is on already. */
  reel: string | null;
  news: boolean;
}
export interface Latest {
  videos: OldVideo[];
  /** `own`: it has a video that was put on it here. */
  reels: { id: string; title: string; own: boolean }[];
}

const SMALL = new Set(["the", "and", "for", "that", "with", "les", "des", "une", "pour", "avec"]);
const wordsOf = (title: string) =>
  new Set(
    title
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLowerCase()
      .replace(/^\s*[a-z]{1,2}\d+[a-z]?\b/, "") // a code in front, like V04A
      .split(/[^\p{L}\p{N}]+/u)
      .filter((w) => w.length > 2 && !SMALL.has(w)),
  );
/** How much two titles say the same, from 0 to 1. */
export function alike(a: string, b: string): number {
  const x = wordsOf(a);
  const y = wordsOf(b);
  if (!x.size || !y.size) return a.trim().toLowerCase() === b.trim().toLowerCase() ? 1 : 0;
  const both = [...x].filter((w) => y.has(w)).length;
  return both / Math.max(Math.min(x.size, y.size), 2);
}
/** Which reel each video could be: the closest titles first, a reel once. The founder has the last word. */
export function guess({ videos, reels }: Latest): Record<string, string> {
  const taken = new Set(videos.flatMap((v) => v.reel ?? []));
  const pairs: Record<string, string> = {};
  const close = videos
    .filter((v) => !v.reel)
    .flatMap((v) =>
      reels
        .filter((r) => !r.own && !taken.has(r.id))
        .map((r) => ({ v: v.id, r: r.id, by: alike(v.title, r.title) })),
    )
    .filter((x) => x.by >= 0.6)
    .sort((a, b) => b.by - a.by);
  for (const { v, r } of close)
    if (!pairs[v] && !taken.has(r)) {
      pairs[v] = r;
      taken.add(r);
    }
  return pairs;
}

/** The photos of whoever came over, copied into our own files. One that can't be read stays where it is. */
export async function copyPhotos(
  store: Store,
  photos: PhotoAway[],
  tell: (n: number) => void,
): Promise<{ done: number; left: number }> {
  let done = 0;
  for (const [i, p] of photos.entries()) {
    tell(i + 1);
    try {
      const from = p.shelf ? await store.wire.watch(`production/${p.shelf}`) : p.pic!;
      const answer = await fetch(from, { referrerPolicy: "no-referrer", credentials: "omit" });
      const blob = await answer.blob();
      if (!answer.ok || !blob.type.startsWith("image/")) continue;
      const file = new File([blob], "photo.jpg", { type: blob.type });
      const photo = await square(file);
      // The small one is what every list shows. The full one is kept beside it, if there is room.
      const full = await store.uploads.send("photo", p.id, await light(file)).catch(() => null);
      await store.press("item", p.id, {
        ...{ kind: p.kind, photo },
        ...(full && { photos: [full] }),
      }).answer;
      done++;
    } catch {
      // It shows from where it is, or not at all: nobody loses anything.
    }
  }
  return { done, left: photos.length - done };
}

export interface OldPage {
  id: string;
  title: string;
  at: string;
  by: string;
  brand: string | null;
  blocks: unknown;
}
const row = (cells: string[]) =>
  `| ${cells.map((c) => c.replace(/\|/g, "\\|").replace(/\n/g, " ")).join(" | ")} |`;
const line = (b: Block): string => {
  const t = b.text ?? "";
  switch (b.type) {
    case "h1":
      return `## ${t}`;
    case "h2":
      return `### ${t}`;
    case "h3":
      return `#### ${t}`;
    case "todo":
      return `- [${b.checked ? "x" : " "}] ${t}`;
    case "bullet":
      return `- ${t}`;
    case "number":
      return `1. ${t}`;
    case "quote":
    case "callout":
      return `> ${t.replace(/\n/g, "\n> ")}`;
    case "divider":
      return "---";
    case "code":
      return `\`\`\`\n${t}\n\`\`\``;
    case "field":
      return `**${b.label ?? ""}** ${t}`;
    case "embed":
    case "image":
      return [t, b.url].filter(Boolean).join(" ");
    case "toggle":
      return [`**${t}**`, b.body].filter(Boolean).join("\n\n");
    case "table": {
      const [head = [], ...rest] = b.rows ?? [];
      return [row(head), row(head.map(() => "---")), ...rest.map(row)].join("\n");
    }
    default:
      return t;
  }
};
/** Every page as one text, that any app opens. */
export const pagesText = (pages: OldPage[]) =>
  pages
    .map((p) =>
      [
        `# ${p.title.trim() || p.at.slice(0, 10)}`,
        [p.at.slice(0, 10), p.by, p.brand].filter(Boolean).join(", "),
        ...readBlocks(p.blocks).map(line),
      ].join("\n\n"),
    )
    .join("\n\n\n");
