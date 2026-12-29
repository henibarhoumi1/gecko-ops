import type { DayRow } from "../shoot/day";
import type { Paper as Invoice } from "../studio/money";
import type { Report, Result } from "../studio/results";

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
  /** A file: a picture of how it should look. */
  still?: string;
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
  /** What the studio sets for itself, in days. */
  settings?: { patience: number; edit_days: number };
  /** Brands whose client still reads in the old portal, by the name they have there. */
  old?: { brand: string; client: string }[];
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
  /** People, places and gear by name, for the same two. */
  book?: { id: string; kind: "person" | "place" | "gear"; name: string; role?: string }[];
  /** Who and where a client is asked about, and for two days what they said. */
  asks?: {
    id: string;
    month: string;
    brand: string;
    name: string;
    state?: "yes" | "no";
    by?: string;
    at: string;
  }[];
  /** For whoever writes to clients: a name, a number and a logo for each brand. */
  reach?: Record<string, { who?: string; phone?: string; logo?: string }>;
  /** The shoot days, the latest first. For the same two. */
  days?: DayRow[];
  /** The months whose client is asked about the brand. Gecko's founder and producer, and the client. */
  forms?: MonthForm[];
  /** Months where a client added ideas nobody at Gecko has read. */
  ideas?: { month: string; n: number }[];
}
/** The questions inside a month, and how far the client is. */
export interface MonthForm {
  month: string;
  kind: "brand" | "kitchen";
  form: Record<string, string | string[]>;
  form_at: string | null;
  form_done: string | null;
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
  /** From the page of the day, when it has one. */
  address?: string;
  map?: string;
}
export interface Month {
  id: string;
  name: string;
  brand: {
    id: string;
    name: string;
    logo?: string;
    voice?: string;
    dos?: string;
    donts?: string;
  };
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
  /** Who and where, for the client to say yes to. */
  asks?: Ask[];
  /** Quotes and invoices that have their number. Only for whoever may see money. */
  docs?: (Invoice & { total: number })[] | null;
  /** What to look at, and ideas, from both sides. */
  refs?: Ref[];
  /** What is kept about this brand, as far as this person may open it. */
  papers?: Paper[];
  /** What the month did. For a client, once Gecko gave it. */
  report?: Report;
  results?: Result[];
  /** For a client: who else can open this. */
  with?: { name: string; me: boolean; decides: boolean; money: boolean }[];
  /** An invitation to help with the day of a collaboration. A wish, never a payment. */
  help?: Help | null;
}
/** One question to a client: is this person, or this place, right? They see this and nothing else about them. */
export interface Ask {
  id: string;
  who: string;
  kind: "person" | "place";
  name: string;
  role?: string;
  photo?: string;
  photos?: string[];
  words?: string;
  state?: "yes" | "no";
  answer?: string;
  by?: string;
  at: string;
}
export interface Help {
  amount: number;
  fr: string;
  en: string;
}
/** A reference or an idea: a link, some words, or both. */
export interface Ref {
  id: string;
  reel: string | null;
  side: Side;
  who: string;
  url: string;
  text: string;
  shown: boolean;
  at: string;
  /** The client's, and Gecko hasn't read it. */
  fresh: boolean;
}
export interface Paper {
  id: string;
  brand: string | null;
  kind: "strategy" | "text" | "link" | "file";
  title: string;
  url: string;
  /** Where the file is on its shelf, its own name, and how big it is. */
  file: string;
  name: string;
  size: number;
  changed_at: string;
  /** Only Gecko is told. */
  who?: "me" | "gecko" | "client";
  mine?: boolean;
  by?: string;
  /** Only when the paper itself is asked for. */
  body?: string;
}
export interface Problem {
  id: string;
  at: string;
  who: string | null;
  page: string;
  what: string;
  presses: { what: string; at: number }[];
}
