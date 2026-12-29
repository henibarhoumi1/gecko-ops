import type { Lang } from "../words";

export type FileKind = "video" | "ad" | "invoice";

/** A file as the client's page gets it. */
export interface Shown {
  id: string;
  kind: FileKind;
  title: string;
  /** Where it lies on the shelf. */
  file: string;
  /** A picture of the video, for before it plays. */
  still: string;
  w: number;
  h: number;
  seconds: number;
}
export interface Kept extends Shown {
  size: number;
  pos: number;
  gone: boolean;
}
export interface Delivery {
  id: string;
  code: string;
  name: string;
  title: string;
  lang: Lang;
  due: number;
  had: number;
  had_on: string | null;
  broll: string;
  finals: string;
  paid_at: string | null;
  closed: boolean;
  files: Kept[];
}
export interface AllDeliveries {
  /** How much of the shared room is taken, in bytes. */
  used: number | null;
  list: Delivery[];
}

/** What a client's page knows. `finals` is there once it is paid, and not a moment before. */
export interface Final {
  name: string;
  title: string;
  lang: Lang;
  due: number;
  had: number;
  had_on: string | null;
  broll: string;
  paid: boolean;
  finals?: string;
  files: Shown[];
}

/** One file on the shelf, and everything on all of them, as Supabase's free plan has it. */
export const MOST = 50 * 1024 * 1024;
export const ROOM = 1024 * 1024 * 1024;

const KINDS: Record<string, [kind: FileKind, type: string]> = {
  mp4: ["video", "video/mp4"],
  m4v: ["video", "video/mp4"],
  mov: ["video", "video/quicktime"],
  webm: ["video", "video/webm"],
  jpg: ["ad", "image/jpeg"],
  jpeg: ["ad", "image/jpeg"],
  png: ["ad", "image/png"],
  webp: ["ad", "image/webp"],
  pdf: ["invoice", "application/pdf"],
};
/** What a dropped file is, from the end of its name: the same drop holds the videos, the ad and the invoice. */
export function kindOf(name: string): { kind: FileKind; type: string; end: string } | null {
  const end = /\.([a-z0-9]+)$/i.exec(name)?.[1]?.toLowerCase() ?? "";
  const found = KINDS[end];
  return found ? { kind: found[0], type: found[1], end } : null;
}
/** "V03_The_morning-jar.mp4" is "V03 The morning jar". */
export const titleOf = (name: string) =>
  name
    .replace(/\.[a-z0-9]+$/i, "")
    .replace(/[_\s]+/g, " ")
    .replace(/(?<=\S)-(?=\S)/g, " ")
    .trim()
    .slice(0, 200);
/** V2 before V10, whatever order they were picked in. */
export const inOrder = <T extends { name: string }>(files: T[]): T[] =>
  [...files].sort((a, b) => a.name.localeCompare(b.name, "en", { numeric: true }));

export const sizeOf = (bytes: number, lang: Lang) => {
  const mb = bytes / 1048576;
  const [n, unit] = mb >= 1000 ? [mb / 1024, "G"] : [mb, "M"];
  const digits = n < 10 && n > 0 ? 1 : 0;
  return `${new Intl.NumberFormat(lang === "fr" ? "fr-FR" : "en-GB", { maximumFractionDigits: digits }).format(n)} ${unit}${lang === "fr" ? "o" : "B"}`;
};
/** "26 November 2026": an invoice's day has its year. */
export const fullDay = (day: string, lang: Lang) => {
  const [y, m, d] = day.split("-").map(Number) as [number, number, number];
  return new Intl.DateTimeFormat(lang === "fr" ? "fr-FR" : "en-GB", { dateStyle: "long" }).format(
    new Date(y, m - 1, d),
  );
};
