// How the app talks to the outside. Screens and the outbox only know this shape, so the robots and the try-it mode can stand
// behind the same screens as the real server.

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
  | "next_deliveries"
  | "next_delivery_save"
  | "next_delivery_paid"
  | "next_delivery_file"
  | "next_delivery_emptied"
  | "lead_delivery"
  | "lead_offer"
  | "lead_seen"
  | "lead_yes"
  | "form_read"
  | "form_save";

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
  /** Puts a file on a shelf: a proposal's pages, a video, or a document. */
  put(shelf: "offers" | "cuts" | "papers" | "deliveries", path: string, file: Blob): Promise<void>;
  /** Takes files of a delivery off their shelf, for good. The shelf refuses the ones that are still shown. */
  take(paths: string[]): Promise<void>;
  /** An address for a video ("cuts/...") or a document ("papers/..."), good for an hour, if this person may open it. */
  watch(file: string): Promise<string>;
  /** Where a file of a proposal or of a delivery can be read. With a name, it is kept under that name instead of shown. */
  file(path: string, name?: string, shelf?: "offers" | "deliveries"): Promise<string>;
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
