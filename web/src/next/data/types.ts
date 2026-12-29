import type { DayRow } from "../shoot/day";

export type Side = "gecko" | "client";
export type Role = "founder" | "producer" | "editor";
export type Step = "idea" | "script" | "shoot" | "edit" | "ready" | "live";
export type Stand = "making" | "sent" | "change";

export interface Me {
  id: string;
  name: string;
  side: Side;
  role: Role | null;
  photo?: string | null;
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
export type Kind =
  | "title"
  | "idea"
  | "hook"
  | "see"
  | "say"
  | "sound"
  | "screen"
  | "slide"
  | "caption"
  | "note";
/** What was given to the other side: words and nothing around them. */
export interface GivenLine {
  id: string;
  kind: Kind;
  text: string;
}
/** What stands beside a line: the shot, who, where, what to bring. Gecko's alone. */
export interface About {
  beat?: string;
  dir?: string;
  size?: string;
  lens?: number;
  cam?: string;
  light?: string;
  sec?: number;
  nice?: boolean;
  where?: string;
  who?: string[];
  bring?: string[];
  alts?: string[];
  /** Read aloud: how long it took, and the mark of the words it was read for. */
  aloud?: { sec: number; of: string };
}
export interface Line extends GivenLine {
  about: About;
  pos: string;
  rev: number;
  /** Somebody else's words on this line, typed at the same time. Kept until looked at. */
  also?: { n: number; text: string }[] | null;
}
export interface Item {
  id: string;
  line: string | null;
  kind: "words" | "note";
  text: string;
  state: "open" | "taken" | "left";
}
/** A reel on its month's page. `lines` only for the side that holds the pen. */
export interface FullReel extends Reel {
  table: number | null;
  if_done: boolean;
  given: GivenLine[] | null;
  agreed: GivenLine[] | null;
  fixed: number;
  /** When the yes that covers `agreed` was given. */
  agreed_at?: string | null;
  items: Item[];
  lines: Line[] | null;
  pos?: string;
  format?: string | null;
  seconds?: number | null;
  job?: string | null;
  code?: string | null;
  /** The latest version of its video this side may watch. */
  cut?: Cut | null;
  /** Every version this side may watch, the latest first. */
  cuts?: Cut[];
  /** The clean files. Locked: they are there, and wait for the balance. */
  final?: Final | null;
  notes?: CutNote[];
  /** What was said on set, for the edit. Gecko's alone. */
  set?: { id: string; text: string; who: string; at: string; about: string }[];
}
export interface Kept {
  id: string;
  name: string;
  size: number;
  type: string;
}
export interface Final {
  locked?: boolean;
  files?: Kept[];
  link?: string;
  caption?: string;
  /** The words on the cover. */
  title?: string;
  cover?: Kept;
}
/** What there is to look at in a version: a video, maybe with a second start, or the pictures of a set. */
export interface Shown {
  file?: string | null;
  seconds?: number | null;
  b?: { file: string; seconds: number | null };
  files?: Kept[];
  changed: string;
}
export interface Cut extends Shown {
  v: number;
  at: string;
  given: boolean;
}
/** Something said about a version: on a second, on the second start, on a picture, or on the whole. */
export interface CutNote {
  id: string;
  v: number;
  /** The file it is about, when a version has more than one. */
  on?: string | null;
  spot: number | null;
  text: string;
  state: "open" | "taken" | "left";
  who: string;
  mine: boolean;
  at: string;
}
export interface Payment {
  id: string;
  label: string;
  amount: number;
  paid_on: string | null;
  opens: "shoot" | "files" | null;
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
  /** Leads waiting for today. */
  due?: number;
  /** Who works here. Only for the founder. */
  team?: {
    id: string;
    name: string;
    role: Role;
    in: boolean;
    link: { until: string } | null;
    photo?: string | null;
  }[];
  /** For a client: who they work with. */
  host?: { name: string; photo: string | null } | null;
  /** Only for whoever sells: the founder and the producer. */
  offers?: Offer[];
  /** The shoot days, the latest first. For the same two. */
  days?: DayRow[];
}
/** A proposal as a link, as Gecko sees it. */
export interface Offer {
  id: string;
  brand: string;
  name: string;
  /** The end of its address: "brookie-x7k2m9". */
  code: string;
  title: string;
  lang: "fr" | "en";
  price: number;
  deposit: number;
  /** How they pay. A lead reads it once they said yes. */
  pay: string;
  at: string;
  seen: number;
  seen_at: string | null;
  yes_at: string | null;
  contact: { name: string; phone: string; email: string } | null;
  paid_at: string | null;
  month: string | null;
  closed: boolean;
  /** What they answered about their brand, as far as they got. */
  form?: Record<string, string | string[]>;
  form_at?: string | null;
  form_done?: string | null;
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
/** When the month is filmed, and what the client has ready for it. */
export interface Shoot {
  /** "2027-01-20" */
  day: string;
  /** "09:30", or nothing yet. */
  at: string | null;
  place: string;
  ready: string[];
}
export interface Month {
  id: string;
  name: string;
  brand: { id: string; name: string };
  n: number;
  reels: FullReel[];
  /** How many hooks of each reel get filmed. */
  hooks: number;
  /** May this person write, send and say yes here? */
  may: boolean;
  more: number;
  shoot?: Shoot | null;
  /** Only for whoever may see money. */
  money?: Payment[] | null;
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
