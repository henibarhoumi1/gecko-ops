export type Side = "gecko" | "client";
export type Role = "founder" | "producer" | "editor";
export type Step = "idea" | "script" | "shoot" | "edit" | "ready" | "live";
export type Stand = "making" | "sent" | "change";

export interface Me {
  id: string;
  name: string;
  side: Side;
  role: Role | null;
}
export interface Brand {
  id: string;
  name: string;
  /** The live number: it goes up when there is something new for this side. */
  n: number;
}
export interface Reel {
  id: string;
  kind: "reel" | "carousel" | "photos";
  title: string;
  step: Step;
  stand: Stand;
  turn: Side | "nobody";
  scope: "idea" | "all" | null;
  since: string;
}
export interface MonthRow {
  id: string;
  brand: string;
  /** "2027-01", or any name somebody gave it. */
  name: string;
  reels: Reel[];
}
export interface Home {
  me: Me | null;
  may_begin?: boolean;
  brands: Brand[];
  months: MonthRow[];
  problems: number | null;
}
export interface Person {
  id: string;
  name: string;
  decides: boolean;
  money: boolean;
  /** They have opened their link. */
  in: boolean;
  /** A link nobody has opened yet. No day: it hasn't reached the server. */
  link: { until: string } | null;
}
export interface LogLine {
  id: string;
  at: string;
  what: string;
  who: string;
  me: boolean;
  name: string | null;
  undone: boolean;
}
export interface Month {
  id: string;
  name: string;
  brand: { id: string; name: string };
  n: number;
  reels: Reel[];
  more: number;
  people: Person[] | null;
  log: LogLine[] | null;
}
export interface Problem {
  id: string;
  at: string;
  who: string | null;
  page: string;
  what: string;
  presses: { what: string; at: number }[];
}
