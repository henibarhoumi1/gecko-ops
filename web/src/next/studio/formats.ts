import type { About, Kind } from "../data/types";
import type { ReelKind } from "../write/page";
import type { List, Thing } from "./things";

/** A format of our own, made out of a reel somebody wrote. */
export interface OwnFormat extends Thing {
  kind: "format";
  name: string;
  line?: string;
  why?: string;
  seconds?: number;
  reel_kind?: ReelKind;
  lines: { kind: Kind; text?: string; about?: About }[];
}
export interface Formats extends List {
  items: OwnFormat[];
  /** For each format, the views of every reel that used it. */
  did: Record<string, number[]>;
}
