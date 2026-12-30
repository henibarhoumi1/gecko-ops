import type { Lang } from "../words";
import type { Device } from "./visit";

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
  seen: {
    n: number;
    last: string | null;
    /** How many of the videos that are on it now were played. */
    watched: number;
    /** Set when it is older than the counting. */
    from: string | null;
  };
}
/** What was played or opened, in one visit or in all of them. */
export interface Look {
  item: string;
  kind: FileKind | "broll" | "finals";
  n: number;
  sec: number;
  part: number;
  bad: boolean;
  last: string;
}
export interface Visit {
  id: string;
  at: string;
  last: string;
  stay: number;
  nth: number;
  device: Omit<Device, "kind"> & { kind: Device["kind"] | null };
  looks: (Look & { title: string; first: string })[];
}
export interface Visits {
  n: number;
  stay: number;
  /** Browsers that opened it for the first time, and visits that couldn't say. */
  devices: number;
  unsure: number;
  items: Look[];
  list: Visit[];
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

const TUNIS = "Africa/Tunis";
/** "31 Dec at 11:20", by the clock in Tunis wherever it is read. Another year is said. */
export const moment = (at: string, lang: Lang, now = new Date()) => {
  const where = lang === "fr" ? "fr-FR" : "en-GB";
  const year = (d: Date) =>
    new Intl.DateTimeFormat("en", { year: "numeric", timeZone: TUNIS }).format(d);
  const d = new Date(at);
  const day = new Intl.DateTimeFormat(where, {
    ...{ day: "numeric", month: "short", timeZone: TUNIS },
    ...(year(d) !== year(now) && { year: "numeric" }),
  }).format(d);
  return `${day} ${lang === "fr" ? "à" : "at"} ${clock(at)}`;
};
export const clock = (at: string) =>
  new Intl.DateTimeFormat("en-GB", { hour: "2-digit", minute: "2-digit", timeZone: TUNIS }).format(
    new Date(at),
  );
/** "4 min 12 s", "1 h 05 min". */
export const lasting = (seconds: number) => {
  const s = Math.round(seconds);
  const m = Math.floor(s / 60);
  if (m >= 60) return `${Math.floor(m / 60)} h ${String(m % 60).padStart(2, "0")} min`;
  return m ? `${m} min${s % 60 ? ` ${s % 60} s` : ""}` : `${s} s`;
};
