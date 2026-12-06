import { ctaLine } from "@/features/scripts/model";
import { locale, t } from "@/lib/i18n";

/**
 * Shoot Day: one live page per shoot day, the same for the team and the client
 * (supabase/migrations/202611210001_shoot_days.sql). The database decides what each person sees and may do.
 */

export type ReelStatus = "todo" | "shooting" | "done" | "pickup";
export type DayState = "planned" | "live" | "wrapped";
export type PersonSide = "gecko" | "crew" | "talent" | "client";

export const REEL_STATUSES: ReelStatus[] = ["todo", "shooting", "done", "pickup"];
export const PERSON_SIDES: PersonSide[] = ["gecko", "crew", "talent", "client"];

/** One line of a script as it is stored (scripts/model.ts ScriptLine). */
export interface StoredLine {
  see?: string;
  hear?: string;
  text?: string;
  part?: string;
}

export interface ShootReel {
  id: string;
  scriptId: string;
  title: string;
  style: string;
  seconds: number;
  scriptStatus: string;
  position: number;
  slot: string;
  status: ReelStatus;
  note: string;
  linesDone: string[];
  lineChanges: Record<string, string>;
  /** The shots picked from the library for each line: { "beat-2": ["wide", "ots"] }. */
  lineShots: Record<string, string[]>;
  updatedBy: string;
  updatedAt: string;
  /** False when the client can't read the lines yet (a draft). */
  shared: boolean;
  hooks: StoredLine[];
  beats: StoredLine[];
  cta: string;
  /** The hook the client chose, if any. */
  hook: number | null;
  talent: string[];
  set: string | null;
  props: string[];
  extraProps: string;
}

export interface ShootPerson {
  id: string;
  name: string;
  role: string;
  side: PersonSide;
  callTime: string | null;
  /** Team only. */
  phone: string | null;
}

export interface ShootLogEntry {
  id: string;
  body: string;
  fromClient: boolean;
  authorName: string;
  createdAt: string;
}

export type BlockKind = "scene" | "break" | "setup" | "move" | "other";
export const BLOCK_KINDS: BlockKind[] = ["scene", "setup", "break", "move", "other"];

/** One block of the day's plan, hour by hour. */
export interface ScheduleBlock {
  id: string;
  /** HH:MM or "" */
  time: string;
  end: string;
  title: string;
  kind: BlockKind;
  reelIds: string[];
  note: string;
  done: boolean;
}

export const ESSENTIAL_KEYS = [
  "keys",
  "parking",
  "food",
  "wardrobe",
  "rules",
  "power",
  "wifi",
  "contact",
] as const;
export type EssentialKey = (typeof ESSENTIAL_KEYS)[number];
export type Essentials = Partial<Record<EssentialKey, string>>;

export type PayMethod = "cash" | "transfer" | "card" | "other";
export const PAY_METHODS: PayMethod[] = ["cash", "transfer", "card", "other"];

/** One line of the day's money. Team only. */
export interface LedgerItem {
  id: string;
  label: string;
  amount: number;
  to: string;
  method: PayMethod;
  paid: boolean;
  note: string;
  kind: "cost" | "income";
}

/** One b-roll shot to get on the day, ticked when it's in the can. */
export interface BrollItem {
  id: string;
  title: string;
  group: string;
  /** An id from the shot library, or "". */
  shot: string;
  done: boolean;
  note: string;
}

/** Something the brand sends to the set, or a combo of them shot together. */
export interface ShootProduct {
  id: string;
  kind: "product" | "combo";
  name: string;
  /** Size, scents, price: one line. */
  detail: string;
  /** How many pieces are on set. */
  count: number;
  /** An https link to a photo, or "". */
  image: string;
  /** How to film it, or what the combo is for. */
  note: string;
  /** For a combo: the product ids in it. */
  items: string[];
}

/** One line of a brief: a rule, a step to tick, a row of a table. */
export interface BriefItem {
  id: string;
  label: string;
  text: string;
  /** A clock time or a short tag ("07:30", "x3"). */
  time: string;
  done: boolean;
}

export type BriefSectionKind =
  | "rules"
  | "steps"
  | "list"
  | "table"
  | "text"
  | "phrases"
  | "callout"
  | "facts";

export interface BriefSection {
  id: string;
  title: string;
  kind: BriefSectionKind;
  note: string;
  items: BriefItem[];
}

/** A page for one person's role on the day, or the campaign overview shown on Now. */
export interface ShootBrief {
  id: string;
  kind: "role" | "overview";
  /** For a role: who it's for, the name of the tab. */
  person: string;
  title: string;
  intro: string;
  /** An https link or a path in the production photo bucket, or "". */
  photo: string;
  sections: BriefSection[];
}

const SECTION_KINDS: readonly BriefSectionKind[] = [
  "rules",
  "steps",
  "list",
  "table",
  "text",
  "phrases",
  "callout",
  "facts",
];

export function normaliseBriefs(value: unknown): ShootBrief[] {
  return arr(value).map((b, i) => {
    const q = obj(b);
    return {
      id: str(q.id) || `b${i + 1}`,
      kind: q.kind === "overview" ? ("overview" as const) : ("role" as const),
      person: str(q.person),
      title: str(q.title),
      intro: str(q.intro),
      photo: str(q.photo),
      sections: arr(q.sections).map((x, j) => {
        const sq = obj(x);
        return {
          id: str(sq.id) || `s${j + 1}`,
          title: str(sq.title),
          kind: oneOf(sq.kind, SECTION_KINDS, "list"),
          note: str(sq.note),
          items: arr(sq.items).map((y, k) => {
            const iq = obj(y);
            return {
              id: str(iq.id) || `i${k + 1}`,
              label: str(iq.label),
              text: str(iq.text),
              time: str(iq.time),
              done: iq.done === true,
            };
          }),
        };
      }),
    };
  });
}

/** Ticks one step of a brief, leaving everything else as it is. */
export function tickBrief(
  briefs: readonly ShootBrief[],
  briefId: string,
  sectionId: string,
  itemId: string,
  done: boolean,
): ShootBrief[] {
  return briefs.map((b) =>
    b.id !== briefId
      ? b
      : {
          ...b,
          sections: b.sections.map((s) =>
            s.id !== sectionId
              ? s
              : { ...s, items: s.items.map((i) => (i.id === itemId ? { ...i, done } : i)) },
          ),
        },
  );
}

export interface ShootDay {
  id: string;
  /** The project the day belongs to; missing on a database without projects yet. */
  projectId?: string | null;
  /** YYYY-MM-DD */
  day: string;
  title: string;
  callTime: string | null;
  wrapTime: string | null;
  place: string;
  address: string;
  mapLink: string;
  notes: string;
  state: DayState;
  /** Team only. */
  privateNotes: string | null;
  schedule: ScheduleBlock[];
  essentials: Essentials;
  /** Team only: null for the client and crew links. */
  ledger: LedgerItem[] | null;
  broll: BrollItem[];
  /** Missing on a database without the products column yet: then empty. */
  products: ShootProduct[];
  /** Role pages and the campaign overview; empty on a database without them yet. */
  briefs: ShootBrief[];
  authorName: string;
  updatedAt: string;
  reels: ShootReel[];
  people: ShootPerson[];
  log: ShootLogEntry[];
}

export interface PlanScript {
  id: string;
  title: string;
  status: string;
  style: string;
}

export interface ShootPage {
  team: boolean;
  canPlan: boolean;
  canTick: boolean;
  days: ShootDay[];
  scripts: PlanScript[];
}

/** One shoot in the team's list across clients. */
export interface TeamShoot {
  id: string;
  clientId: string;
  brand: string;
  day: string;
  title: string;
  callTime: string | null;
  place: string;
  state: DayState;
  reels: number;
  done: number;
}

const str = (v: unknown): string => (typeof v === "string" ? v : "");
const strOrNull = (v: unknown): string | null => (typeof v === "string" && v ? v : null);
const arr = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);
const obj = (v: unknown): Record<string, unknown> =>
  v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : {};
const num = (v: unknown, fallback = 0): number =>
  typeof v === "number" && Number.isFinite(v) ? v : fallback;
const oneOf = <T extends string>(v: unknown, options: readonly T[], fallback: T): T =>
  options.includes(v as T) ? (v as T) : fallback;

function normaliseLine(v: unknown): StoredLine {
  const o = obj(v);
  return { see: str(o.see), hear: str(o.hear), text: str(o.text), part: str(o.part) };
}

function normaliseShots(v: unknown): Record<string, string[]> {
  const out: Record<string, string[]> = {};
  for (const [k, value] of Object.entries(obj(v))) {
    const ids = arr(value).filter((x): x is string => typeof x === "string");
    if (ids.length) out[k] = ids;
  }
  return out;
}

export function normaliseBlock(v: unknown, i = 0): ScheduleBlock {
  const o = obj(v);
  return {
    id: str(o.id) || `b${i + 1}`,
    time: str(o.time),
    end: str(o.end),
    title: str(o.title),
    kind: oneOf(o.kind, BLOCK_KINDS, "scene"),
    reelIds: arr(o.reelIds).filter((x): x is string => typeof x === "string"),
    note: str(o.note),
    done: o.done === true,
  };
}

function normaliseEssentials(v: unknown): Essentials {
  const o = obj(v);
  const out: Essentials = {};
  for (const k of ESSENTIAL_KEYS) if (typeof o[k] === "string" && o[k]) out[k] = o[k];
  return out;
}

export function normaliseLedger(v: unknown): LedgerItem[] {
  return arr(v).map((m, i) => {
    const o = obj(m);
    return {
      id: str(o.id) || `m${i + 1}`,
      label: str(o.label),
      amount: Math.max(0, num(o.amount)),
      to: str(o.to),
      method: oneOf(o.method, PAY_METHODS, "cash"),
      paid: o.paid === true,
      note: str(o.note),
      kind: oneOf(o.kind, ["cost", "income"] as const, "cost"),
    };
  });
}

function normaliseReel(v: unknown): ShootReel {
  const o = obj(v);
  const changes: Record<string, string> = {};
  for (const [k, value] of Object.entries(obj(o.lineChanges)))
    if (typeof value === "string") changes[k] = value;
  return {
    id: str(o.id),
    scriptId: str(o.scriptId),
    title: str(o.title),
    style: str(o.style),
    seconds: num(o.seconds, 30),
    scriptStatus: str(o.scriptStatus),
    position: num(o.position),
    slot: str(o.slot),
    status: oneOf(o.status, REEL_STATUSES, "todo"),
    note: str(o.note),
    linesDone: arr(o.linesDone).filter((k): k is string => typeof k === "string"),
    lineChanges: changes,
    lineShots: normaliseShots(o.lineShots),
    updatedBy: str(o.updatedBy),
    updatedAt: str(o.updatedAt),
    shared: o.shared !== false,
    hooks: arr(o.hooks).map(normaliseLine),
    beats: arr(o.beats).map(normaliseLine),
    cta: str(o.cta),
    hook: typeof o.hook === "number" ? o.hook : null,
    talent: arr(o.talent).filter((x): x is string => typeof x === "string"),
    set: strOrNull(o.set),
    props: arr(o.props).filter((x): x is string => typeof x === "string"),
    extraProps: str(o.extraProps),
  };
}

export function normaliseDay(v: unknown): ShootDay {
  const o = obj(v);
  return {
    id: str(o.id),
    projectId: strOrNull(o.projectId),
    day: str(o.day),
    title: str(o.title),
    callTime: strOrNull(o.callTime),
    wrapTime: strOrNull(o.wrapTime),
    place: str(o.place),
    address: str(o.address),
    mapLink: str(o.mapLink),
    notes: str(o.notes),
    state: oneOf(o.state, ["planned", "live", "wrapped"] as const, "planned"),
    privateNotes: typeof o.privateNotes === "string" ? o.privateNotes : null,
    schedule: arr(o.schedule).map(normaliseBlock),
    essentials: normaliseEssentials(o.essentials),
    ledger: Array.isArray(o.ledger) ? normaliseLedger(o.ledger) : null,
    broll: arr(o.broll).map((b, i) => {
      const q = obj(b);
      return {
        id: str(q.id) || `r${i + 1}`,
        title: str(q.title),
        group: str(q.group),
        shot: str(q.shot),
        done: q.done === true,
        note: str(q.note),
      };
    }),
    products: arr(o.products).map((x, i) => {
      const q = obj(x);
      const image = str(q.image);
      return {
        id: str(q.id) || `p${i + 1}`,
        kind: q.kind === "combo" ? ("combo" as const) : ("product" as const),
        name: str(q.name),
        detail: str(q.detail),
        count: typeof q.count === "number" && q.count >= 0 ? q.count : 1,
        image: image.startsWith("https://") ? image : "",
        note: str(q.note),
        items: arr(q.items).filter((v): v is string => typeof v === "string"),
      };
    }),
    briefs: normaliseBriefs(o.briefs),
    authorName: str(o.authorName),
    updatedAt: str(o.updatedAt),
    reels: arr(o.reels).map(normaliseReel),
    people: arr(o.people).map((p) => {
      const q = obj(p);
      return {
        id: str(q.id),
        name: str(q.name),
        role: str(q.role),
        side: oneOf(q.side, PERSON_SIDES, "crew"),
        callTime: strOrNull(q.callTime),
        phone: strOrNull(q.phone),
      };
    }),
    log: arr(o.log).map((l) => {
      const q = obj(l);
      return {
        id: str(q.id),
        body: str(q.body),
        fromClient: q.fromClient === true,
        authorName: str(q.authorName),
        createdAt: str(q.createdAt),
      };
    }),
  };
}

export function normaliseShootPage(data: unknown): ShootPage {
  const o = obj(data);
  return {
    team: o.team === true,
    canPlan: o.canPlan === true,
    canTick: o.canTick === true,
    days: arr(o.days).map(normaliseDay),
    scripts: arr(o.scripts).map((s) => {
      const q = obj(s);
      return { id: str(q.id), title: str(q.title), status: str(q.status), style: str(q.style) };
    }),
  };
}

export function normaliseTeamShoots(data: unknown): TeamShoot[] {
  return arr(data).map((v) => {
    const o = obj(v);
    return {
      id: str(o.id),
      clientId: str(o.clientId),
      brand: str(o.brand),
      day: str(o.day),
      title: str(o.title),
      callTime: strOrNull(o.callTime),
      place: str(o.place),
      state: oneOf(o.state, ["planned", "live", "wrapped"] as const, "planned"),
      reels: num(o.reels),
      done: num(o.done),
    };
  });
}

// ---------- the reader ----------

export type LineKind = "hook" | "beat" | "cta";

/** One line to read to the talent, in the order it gets shot. */
export interface ReaderLine {
  /** The key the script uses for this line: hook-0, beat-3, cta. */
  key: string;
  kind: LineKind;
  /** For hooks: 0 for A, 1 for B… */
  index: number;
  /** What the talent says, with any change made on set. */
  words: string;
  /** The words as written, when they were changed on set. */
  written: string | null;
  /** What we see: a direction for the talent and the camera, with any change made on set. */
  see: string;
  /** The direction as written, when it was changed on set. */
  seeWritten: string | null;
  /** Words on screen, added in the edit. */
  onScreen: string;
  /** The hook the client picked. */
  chosen: boolean;
}

/** A line's spoken words: what is heard, or else the words on screen. */
const spoken = (l: StoredLine) => (l.hear?.trim() || l.text?.trim() || "").trim();

/** Every line of a reel to read, hook options first (each gets shot), then the body, then the call to action. */
export function readerLines(reel: ShootReel): ReaderLine[] {
  const lines: ReaderLine[] = [];
  const add = (key: string, kind: LineKind, index: number, l: StoredLine, chosen = false) => {
    const written = spoken(l);
    const changed = reel.lineChanges[key];
    const words = changed ?? written;
    const seeAsWritten = l.see?.trim() ?? "";
    const seeChanged = reel.lineChanges[`${key}:see`];
    const see = seeChanged ?? seeAsWritten;
    if (!words && !see) return;
    lines.push({
      key,
      kind,
      index,
      words,
      written: changed !== undefined && changed !== written ? written : null,
      see,
      seeWritten: seeChanged !== undefined && seeChanged !== seeAsWritten ? seeAsWritten : null,
      onScreen: l.hear?.trim() ? (l.text?.trim() ?? "") : "",
      chosen,
    });
  };
  reel.hooks.slice(0, 3).forEach((h, i) => add(`hook-${i}`, "hook", i, h, reel.hook === i));
  reel.beats.slice(0, 100).forEach((b, i) => add(`beat-${i}`, "beat", i, b));
  const cta = ctaLine(reel.cta);
  if (cta.hear?.trim() || cta.see?.trim() || cta.text?.trim() || reel.lineChanges.cta)
    add("cta", "cta", 0, cta);
  return lines;
}

/** "Hook A", "Line 3", "Call to action". */
export function lineLabel(line: ReaderLine, beatNumber: number): string {
  if (line.kind === "hook")
    return `${t("Hook", "Accroche")} ${String.fromCharCode(65 + line.index)}`;
  if (line.kind === "cta") return t("Call to action", "Appel à l'action");
  return `${t("Line", "Ligne")} ${beatNumber}`;
}

/** Ticks a line read, or un-ticks it, keeping each key once and in a stable order. */
export function toggleLine(done: readonly string[], key: string, on: boolean): string[] {
  const set = new Set(done);
  if (on) set.add(key);
  else set.delete(key);
  return [...set].sort();
}

/** The words as said on set: a change only when they differ from what's written; an empty change goes away. */
export function changeLine(
  changes: Readonly<Record<string, string>>,
  key: string,
  words: string,
  written: string,
): Record<string, string> {
  const next = { ...changes };
  const said = words.trim();
  if (!said || said === written.trim()) delete next[key];
  else next[key] = said;
  return next;
}

/** Changes a line on set: what is said and what we see. The script stays as written. */
export function editLine(
  changes: Readonly<Record<string, string>>,
  line: Pick<ReaderLine, "key" | "words" | "written" | "see" | "seeWritten">,
  next: { words: string; see: string },
): Record<string, string> {
  const out = changeLine(changes, line.key, next.words, line.written ?? line.words);
  return changeLine(out, `${line.key}:see`, next.see, line.seeWritten ?? line.see);
}

/** About how long the lines take to say, at the pace of an ad (2.5 words a second). */
export function readSeconds(lines: readonly ReaderLine[]): number {
  const count = lines.reduce((n, l) => n + l.words.split(/\s+/).filter(Boolean).length, 0);
  return Math.round(count / 2.5);
}

// ---------- the day ----------

export interface Progress {
  total: number;
  done: number;
  shooting: number;
  pickup: number;
}

export function progress(reels: readonly Pick<ShootReel, "status">[]): Progress {
  return {
    total: reels.length,
    done: reels.filter((r) => r.status === "done").length,
    shooting: reels.filter((r) => r.status === "shooting").length,
    pickup: reels.filter((r) => r.status === "pickup").length,
  };
}

/** The reel to shoot next: the one being shot, or else the first not done. */
export function nextReel<T extends Pick<ShootReel, "status">>(reels: readonly T[]): T | null {
  return (
    reels.find((r) => r.status === "shooting") ?? reels.find((r) => r.status === "todo") ?? null
  );
}

export function statusName(status: ReelStatus): string {
  return {
    todo: t("To shoot", "À tourner"),
    shooting: t("Shooting", "En cours"),
    done: t("Done", "Fait"),
    pickup: t("Needs a pick-up", "À retourner"),
  }[status];
}

export function stateName(state: DayState): string {
  return {
    planned: t("Planned", "Prévu"),
    live: t("Shooting now", "Tournage en cours"),
    wrapped: t("Wrapped", "Terminé"),
  }[state];
}

export function sideName(side: PersonSide): string {
  return {
    gecko: "Gecko",
    crew: t("Crew", "Équipe"),
    talent: t("Talent", "Talents"),
    client: t("Client", "Client"),
  }[side];
}

/** "Wed 25 Nov" */
export function dayLabel(iso: string): string {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(iso)) return iso;
  return new Date(`${iso}T12:00:00`).toLocaleDateString(locale(), {
    weekday: "short",
    day: "numeric",
    month: "short",
  });
}

/** Today, tomorrow, in 3 days, 2 days ago. */
export function relativeDay(iso: string, today: string): string {
  const days = Math.round(
    (Date.parse(`${iso}T12:00:00Z`) - Date.parse(`${today}T12:00:00Z`)) / 86_400_000,
  );
  if (Number.isNaN(days)) return "";
  if (days === 0) return t("Today", "Aujourd'hui");
  if (days === 1) return t("Tomorrow", "Demain");
  if (days === -1) return t("Yesterday", "Hier");
  if (days > 1) return t(`In ${days} days`, `Dans ${days} jours`);
  return t(`${-days} days ago`, `Il y a ${-days} jours`);
}

/** Upcoming days first (soonest first), then past days (most recent first). */
export function splitDays<T extends { day: string }>(
  days: readonly T[],
  today: string,
): { upcoming: T[]; past: T[] } {
  const upcoming = days.filter((d) => d.day >= today).sort((a, b) => a.day.localeCompare(b.day));
  const past = days.filter((d) => d.day < today).sort((a, b) => b.day.localeCompare(a.day));
  return { upcoming, past };
}

/** A map link for the day: the one given, or a search for the address. */
export function mapHref(day: Pick<ShootDay, "mapLink" | "address" | "place">): string | null {
  if (day.mapLink) return day.mapLink;
  const where = day.address.trim() || day.place.trim();
  return where
    ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(where)}`
    : null;
}

/** A WhatsApp link to a phone number, or null when there's no number to dial. */
export function whatsappTo(phone: string | null): string | null {
  const digits = (phone ?? "").replace(/[^\d]/g, "");
  if (digits.length < 8) return null;
  // Tunisian numbers are 8 digits; add the country code when it's missing.
  return `https://wa.me/${digits.length === 8 ? `216${digits}` : digits}`;
}

/** The call sheet as a message for WhatsApp: everything people need to get there on time. */
export function callSheet(brand: string, day: ShootDay): string {
  const out: string[] = [];
  out.push(`*${brand}: ${day.title || t("Shoot day", "Tournage")}*`);
  out.push(dayLabel(day.day));
  if (day.callTime || day.wrapTime)
    out.push(
      [
        day.callTime ? `${t("Call", "Convocation")} ${day.callTime}` : "",
        day.wrapTime ? `${t("Wrap", "Fin")} ${day.wrapTime}` : "",
      ]
        .filter(Boolean)
        .join(" · "),
    );
  const where = [day.place, day.address].filter((s) => s.trim()).join(", ");
  if (where) out.push(`${t("Where", "Où")}: ${where}`);
  const map = mapHref(day);
  if (map) out.push(map);
  if (day.people.length) {
    out.push("");
    out.push(`*${t("People", "Équipe")}*`);
    for (const p of day.people)
      out.push(`- ${p.name}${p.role ? ` (${p.role})` : ""}${p.callTime ? `, ${p.callTime}` : ""}`);
  }
  if (day.reels.length) {
    out.push("");
    out.push(`*${t("Reels", "Vidéos")} (${day.reels.length})*`);
    day.reels.forEach((r, i) => {
      const who = r.talent.length ? `: ${r.talent.join(", ")}` : "";
      out.push(`${i + 1}. ${r.slot ? `${r.slot} ` : ""}${r.title}${who}`);
    });
  }
  const plan = sortSchedule(day.schedule);
  if (plan.length) {
    out.push("");
    out.push(`*${t("Plan", "Programme")}*`);
    for (const b of plan) out.push(`${b.time || "--:--"} ${b.title}`);
  }
  const essentials = ESSENTIAL_KEYS.filter((k) => day.essentials[k]?.trim());
  if (essentials.length) {
    out.push("");
    for (const k of essentials) out.push(`${essentialName(k)}: ${day.essentials[k]!.trim()}`);
  }
  if (day.notes.trim()) {
    out.push("");
    out.push(day.notes.trim());
  }
  return out.join("\n");
}

// ---------- the plan of the day ----------

export function blockKindName(kind: BlockKind): string {
  return {
    scene: t("Scene", "Scène"),
    setup: t("Set-up", "Installation"),
    break: t("Break", "Pause"),
    move: t("Move", "Déplacement"),
    other: t("Other", "Autre"),
  }[kind];
}

export function essentialName(key: EssentialKey): string {
  return {
    keys: t("Keys and access", "Clés et accès"),
    parking: t("Parking", "Parking"),
    food: t("Food and water", "Repas et eau"),
    wardrobe: t("Wardrobe", "Tenues"),
    rules: t("House rules", "Règles du lieu"),
    power: t("Power and light", "Électricité et lumière"),
    wifi: t("Wifi", "Wifi"),
    contact: t("Who to call", "Qui appeler"),
  }[key];
}

export function methodName(method: PayMethod): string {
  return {
    cash: t("Cash", "Espèces"),
    transfer: t("Transfer", "Virement"),
    card: t("Card", "Carte"),
    other: t("Other", "Autre"),
  }[method];
}

/** A short id for a new block or payment, unique enough within one day. */
export function newId(prefix: string): string {
  return `${prefix}${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`.slice(
    0,
    40,
  );
}

const minutesOf = (hhmm: string): number | null => {
  const m = /^(\d{2}):(\d{2})$/.exec(hhmm);
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
};

export const hhmm = (minutes: number): string => {
  const m = ((Math.round(minutes) % 1440) + 1440) % 1440;
  return `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`;
};

/** Blocks by start time; blocks without a time keep their place at the end. */
export function sortSchedule(blocks: readonly ScheduleBlock[]): ScheduleBlock[] {
  return blocks
    .map((b, i) => ({ b, i, m: minutesOf(b.time) }))
    .sort((a, z) => (a.m ?? 9999) - (z.m ?? 9999) || a.i - z.i)
    .map((x) => x.b);
}

export interface Where {
  /** The block that should be happening now, by the clock. */
  now: ScheduleBlock | null;
  /** The first block not ticked done. */
  current: ScheduleBlock | null;
  /** Minutes behind the plan: the first open block started this long ago (0 when on time). */
  late: number;
}

/** Where the day stands at a time of day (HH:MM). */
export function whereNow(blocks: readonly ScheduleBlock[], at: string): Where {
  const sorted = sortSchedule(blocks);
  const clock = minutesOf(at) ?? 0;
  const now =
    [...sorted].reverse().find((b) => {
      const m = minutesOf(b.time);
      return m !== null && m <= clock;
    }) ?? null;
  const current = sorted.find((b) => !b.done) ?? null;
  const start = current ? minutesOf(current.time) : null;
  const nextIndex = current ? sorted.indexOf(current) + 1 : -1;
  const nextStart = nextIndex > 0 ? minutesOf(sorted[nextIndex]?.time ?? "") : null;
  // Behind when the open block should already be over: the next one's start (or its own end) has passed.
  const shouldEnd = (current && minutesOf(current.end)) ?? nextStart;
  const late = start !== null && shouldEnd !== null && clock > shouldEnd ? clock - shouldEnd : 0;
  return { now, current, late };
}

/**
 * A first plan from the reels in their order: set-up at the call time, each reel a scene of
 * `perReel` minutes, a break at `lunchAt` for `lunchFor` minutes, wrap after the last reel.
 */
export function draftSchedule(
  day: Pick<ShootDay, "callTime" | "reels">,
  opts: { perReel?: number; lunchAt?: string; lunchFor?: number; setup?: number } = {},
): ScheduleBlock[] {
  const perReel = opts.perReel ?? 45;
  const lunchAt = minutesOf(opts.lunchAt ?? "13:00");
  const lunchFor = opts.lunchFor ?? 30;
  const setup = opts.setup ?? 40;
  let at = minutesOf(day.callTime ?? "") ?? 8 * 60;
  const blocks: ScheduleBlock[] = [];
  const add = (kind: BlockKind, title: string, minutes: number, reelIds: string[] = []) => {
    blocks.push({
      id: newId(kind[0] ?? "b"),
      time: hhmm(at),
      end: hhmm(at + minutes),
      title,
      kind,
      reelIds,
      note: "",
      done: false,
    });
    at += minutes;
  };
  add("setup", t("Set-up: light, set, products", "Installation : lumière, décor, produits"), setup);
  let lunched = lunchAt === null;
  for (const reel of day.reels) {
    if (!lunched && lunchAt !== null && at + perReel / 2 >= lunchAt) {
      add("break", t("Lunch", "Déjeuner"), lunchFor);
      lunched = true;
    }
    add("scene", reel.title, perReel, [reel.id]);
  }
  add("other", t("Wrap: gear check, reset the place", "Fin : matériel, remise en état"), 30);
  return blocks;
}

export interface LedgerTotals {
  costs: number;
  paid: number;
  left: number;
  income: number;
}

export function ledgerTotals(items: readonly LedgerItem[]): LedgerTotals {
  const costs = items.filter((m) => m.kind === "cost");
  const sum = (xs: readonly LedgerItem[]) => xs.reduce((n, m) => n + m.amount, 0);
  const paid = sum(costs.filter((m) => m.paid));
  return {
    costs: sum(costs),
    paid,
    left: sum(costs) - paid,
    income: sum(items.filter((m) => m.kind === "income")),
  };
}

/** "1,300 DT" */
export function money(amount: number): string {
  return `${amount.toLocaleString("en-US", { maximumFractionDigits: 2 })} DT`;
}

// ---------- sets, briefs and products ----------

/** A reel's brief, written in its note as "Label: value" lines (Idea, Products, Must-get…). */
export interface ReelBrief {
  idea: string;
  products: string[];
  must: string[];
  /** Any other "Label: value" line, and free text, in order. */
  other: { label: string; value: string }[];
}

const BRIEF_LINE = /^\s*([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ -]{1,24}):\s*(.*)$/;

export function reelBrief(note: string): ReelBrief {
  const brief: ReelBrief = { idea: "", products: [], must: [], other: [] };
  for (const raw of note.split("\n")) {
    const line = raw.trim();
    if (!line) continue;
    const m = BRIEF_LINE.exec(line);
    const label = m ? m[1]!.trim().toLowerCase() : "";
    const value = m ? m[2]!.trim() : line;
    if (label === "idea" || label === "brief")
      brief.idea = brief.idea ? `${brief.idea} ${value}` : value;
    else if (label === "products" || label === "produits")
      brief.products.push(
        ...value
          .split(",")
          .map((v) => v.trim())
          .filter(Boolean),
      );
    else if (label === "must-get" || label === "must get" || label === "shots")
      brief.must.push(
        ...value
          .split(/\s+·\s+|;/)
          .map((v) => v.trim())
          .filter(Boolean),
      );
    else if (m) brief.other.push({ label: m[1]!.trim(), value });
    else brief.other.push({ label: "", value: line });
  }
  return brief;
}

const fold = (v: string) =>
  v
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .trim();

/** The day's products a brief names, in the brief's order. Names match loosely (case, accents). */
export function briefProducts(brief: ReelBrief, products: readonly ShootProduct[]): ShootProduct[] {
  const items = products.filter((p) => p.kind === "product");
  const out: ShootProduct[] = [];
  for (const name of brief.products) {
    const n = fold(name);
    const hit =
      items.find((p) => fold(p.name) === n) ??
      items.find((p) => fold(p.name).startsWith(n) || n.startsWith(fold(p.name)));
    if (hit && !out.includes(hit)) out.push(hit);
  }
  return out;
}

/** The reels (numbered as on the day) whose brief names a product. */
export function reelsUsing(
  product: ShootProduct,
  reels: readonly ShootReel[],
  products: readonly ShootProduct[],
): number[] {
  const out: number[] = [];
  reels.forEach((r, i) => {
    if (briefProducts(reelBrief(r.note), products).includes(product)) out.push(i + 1);
  });
  return out;
}

/** The b-roll written for one reel: groups named after it ("6 · Break Up With…"). */
export function brollFor(reel: ShootReel, items: readonly BrollItem[]): BrollItem[] {
  const title = fold(reel.title).slice(0, 24);
  if (!title) return [];
  return items.filter((b) => fold(b.group).includes(title));
}

/** The set a block is on: the longest set name its title starts with. */
export function blockSet<T extends { name: string }>(title: string, sets: readonly T[]): T | null {
  const t = fold(title);
  let best: T | null = null;
  for (const s of sets) {
    const n = fold(s.name);
    if (n && t.startsWith(n) && (!best || n.length > fold(best.name).length)) best = s;
  }
  return best;
}
