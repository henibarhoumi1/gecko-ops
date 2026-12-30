// How the app talks to the outside. Screens and the outbox only know this shape, so the robots and the try-it mode can stand
// behind the same screens as the real server.

import type { VisitNow } from "../delivery/visit";

/** The doors a browser can reach in the database: next_* with a login, lead_* with the code of a proposal, form_* with the key of its yes too. */
export type Door =
  | "next_home"
  | "next_as"
  | "next_month"
  | "next_press"
  | "next_type"
  | "next_begin"
  | "next_past"
  | "next_looked"
  | "next_problem"
  | "next_problems"
  | "next_old"
  | "next_leads"
  | "next_lead"
  | "next_calendar"
  | "next_board"
  | "next_form"
  | "next_form_ask"
  | "next_form_save"
  | "next_ref_save"
  | "next_refs_seen"
  | "next_help_save"
  | "next_papers"
  | "next_paper"
  | "next_paper_save"
  | "next_day"
  | "next_list"
  | "next_web"
  | "next_moving"
  | "next_latest"
  | "next_old_pages"
  | "next_aside"
  | "crew_day"
  | "next_deliveries"
  | "next_delivery_save"
  | "next_delivery_paid"
  | "next_delivery_file"
  | "next_delivery_emptied"
  | "next_delivery_visits"
  | "lead_offer"
  | "lead_seen"
  | "lead_yes"
  | "form_read"
  | "form_save"
  | "next_file_start"
  | "next_file_part"
  | "next_file_done"
  | "next_file_open"
  | "next_space";

export type FileKind = "preview" | "final" | "cover" | "receipt" | "photo" | "still";
/** A file that wants to go up. `on` is what it belongs to: a reel, a person, a payment. */
export interface FileAsk {
  id: string;
  kind: FileKind;
  on: string;
  name: string;
  type: string;
  size: number;
  /** Tells this file from another one with the same name, so the same one carries on where it stopped. */
  mark: string;
}
/** A file on its way: how long a part is, and which ones have landed. */
export interface Going {
  id: string;
  store: "r2" | "shelf";
  key: string;
  part: number;
  parts: number[];
  done: boolean;
}
export interface Space {
  used: number;
  all: number;
  store: "r2" | "shelf";
  months: { month: string | null; name: string | null; brand: string | null; size: number }[];
}

export interface Wire {
  /** Asks the database. Throws Refused when the answer is no, Offline when there is no answer. */
  call<T>(door: Door, args?: Record<string, unknown>): Promise<T>;
  /** Whose login this device holds, or null. */
  who(): Promise<string | null>;
  onWho(tell: (id: string | null) => void): () => void;
  /** Sends the team a sign-in link by email. */
  askLink(email: string): Promise<void>;
  /** A client presses "Open my month": turns the secret of the link into a login on this device. */
  openLink(secret: string): Promise<void>;
  leave(): Promise<void>;
  /** Puts a proposal's pages, a document, or a file of a delivery on its shelf. */
  put(shelf: "offers" | "papers" | "deliveries", path: string, file: Blob): Promise<void>;
  /** A file goes up in parts (upload.ts). Every step can be asked again. */
  start(file: FileAsk): Promise<Going>;
  part(going: Going, n: number, piece: Blob, sent: (bytes: number) => void): Promise<void>;
  done(going: Going): Promise<void>;
  /** An address for something in a version ("files/<id>", or an older "cuts/..."), or for a document ("papers/..."), good for a while, if this person may see it. */
  watch(file: string): Promise<string>;
  /** The same for a video or a picture on a page: it plays there, in this browser, and nowhere else. */
  show(file: string): Promise<string>;
  /** Every file of a delivery, for whoever has its code: where it is on its shelf, and where this browser may see it. */
  films(code: string): Promise<Record<string, string>>;
  /** An address that keeps the file on this device, under its own name. */
  keep(id: string): Promise<string>;
  space(): Promise<Space>;
  /** Takes files of a delivery off their shelf, for good. The shelf refuses the ones that are still shown. */
  take(paths: string[]): Promise<void>;
  /** Where a file of a proposal can be read. With a name, it is kept under that name instead of shown. */
  file(path: string, name?: string): Promise<string>;
  /** How a visit to a delivery stands. False: it doesn't count, and nothing more needs telling. `going`: the page may be gone right after. */
  visit(code: string, id: string, now: VisitNow, going: boolean): Promise<boolean>;
  /** This browser belongs to Gecko, until it signs out: its visits to a client's page are not a client's. */
  ours(): Promise<void>;
  /** The live line of one side of a brand. `news` gets a number, `joined` runs each time the line is up again. */
  hear(topic: string, news: (n: number) => void, joined: () => void): () => void;
}

/** The server said no, and why. Asking again gives the same answer. */
export class Refused extends Error {
  constructor(readonly code: string) {
    super(code);
    this.name = "Refused";
  }
}

/** Nobody answered. The same request can go again, with the same id. */
export class Offline extends Error {
  constructor() {
    super("offline");
    this.name = "Offline";
  }
}

/** Every no the database can say. Anything else is a fault of ours, and reports itself. */
const KNOWN = new Set([
  "sign_in",
  "not_found",
  "not_you",
  "paid_already",
  "only_looking",
  "not_now",
  "needs_words",
  "needs_content",
  "needs_items",
  "needs_picks",
  "nothing_new",
  "nothing_to_undo",
  "changed_since",
  "deposit_first",
  "balance_first",
  "month_exists",
  "link_unknown",
  "link_used",
  "link_old",
  "link_replaced",
  "not_ready",
  "email_unknown",
  "slow_down",
  "too_big",
  "no_room",
  "wrong_kind",
  "needs_files",
]);

export const isKnown = (code: string) => KNOWN.has(code);

/** Turns whatever went wrong into one of the two. */
export function reason(problem: { status?: number; code?: string; message?: string }): Error {
  const { status = 0, code = "", message = "" } = problem;
  if (code === "P0001" && message) return new Refused(message);
  if (code === "PGRST202" || code === "PGRST205" || code === "42883")
    return new Refused("not_ready");
  if (status === 401 || code === "PGRST301" || code === "PGRST303") return new Refused("sign_in");
  if (status === 0 || status === 408 || status === 429 || status >= 500) return new Offline();
  return new Refused(message || code || "broken");
}
