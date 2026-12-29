import { useSyncExternalStore } from "react";
import { Offline, Refused, isKnown, type Wire } from "./wire";
import { Outbox, type Outcome } from "./outbox";
import { openShelf, type Parcel, type Shelf } from "./shelf";
import { overHome, overMonth } from "./overlay";
import { Typist, type Op } from "./typist";
import { Uploads } from "./upload";
import type { Home, Month } from "./types";
import { dayPresses, overDay, type Day } from "../shoot/day";
import { overList, type List } from "../studio/things";

/** What the last asking gave: the thing itself, how old it is, and what went wrong since. */
export interface Copy<T> {
  value?: T;
  at?: number;
  /** "offline", or the reason of a no. */
  trouble?: string;
}

export interface State {
  /** out: nobody is signed in. in: somebody is, whoever they are here. */
  phase: "starting" | "out" | "in";
  home: Copy<Home>;
  months: Record<string, Copy<Month>>;
  days: Record<string, Copy<Day>>;
  /** What the studio keeps: "book", "money"... (studio/things.ts). */
  lists: Record<string, Copy<List>>;
  waiting: number;
  /** The last try to send got no answer. */
  silent: boolean;
}

export interface Note {
  id: string;
  /** A known no from the server, or a thing that happened. */
  kind: "refused" | "done";
  what: string;
  name?: string;
  undo?: () => void;
}

const NOTHING = { home: {}, months: {}, days: {}, lists: {}, waiting: 0, silent: false };

interface Options {
  shelf?: (person: string) => Promise<Shelf>;
  pause?: (ms: number, wake: AbortSignal) => Promise<void>;
  page?: () => string;
  /** Gecko looks at a client's screens (data/look.ts). Nothing pressed here goes anywhere. */
  looking?: boolean;
}

const isDay = (what: string) => what.startsWith("day ");
const isList = (what: string) => what.startsWith("list ");
const shelfName = (what: string) => (isDay(what) || isList(what) ? what : `month ${what}`);

/**
 * Everything the screens show, and the only way they change anything. Reads come from the server and stay on the device for
 * when it can't be reached. Presses go to the outbox and show at once. A live number says when to read again: no timers.
 */
export class Store {
  #state: State = { ...NOTHING, phase: "starting" };
  #listeners = new Set<() => void>();
  #notes = new Set<(n: Note) => void>();
  #person: string | null = null;
  #shelf: Shelf | null = null;
  #outbox: Outbox | null = null;
  #hearing = new Map<string, () => void>();
  #reading = new Map<string, { again: boolean; run: Promise<void> }>();
  /** Sent and counted, but the copy on screen was read before that. They stay on top until a newer copy comes. */
  #landed: { parcel: Parcel; reads: number; needs: Set<string> }[] = [];
  #reads = 0;
  #open = new Set<string>();
  #trail: { what: string; at: number }[] = [];
  #offs: (() => void)[] = [];
  #turn: Promise<void> = Promise.resolve();
  readonly typist = new Typist(
    (ops) => this.#hand(ops),
    600,
    () => this.#set({}), // "Saved" stops being true with the first letter
  );

  readonly uploads: Uploads;

  constructor(
    readonly wire: Wire,
    private o: Options = {},
  ) {
    this.uploads = new Uploads(wire, o.pause);
  }

  get looking(): boolean {
    return !!this.o.looking;
  }

  // ---------- for the screens ----------
  subscribe = (tell: () => void) => {
    this.#listeners.add(tell);
    return () => void this.#listeners.delete(tell);
  };
  get = () => this.#state;
  onNote = (tell: (n: Note) => void) => {
    this.#notes.add(tell);
    return () => void this.#notes.delete(tell);
  };

  #set(part: Partial<State>) {
    this.#state = { ...this.#state, ...part };
    this.#listeners.forEach((f) => f());
  }
  #tell(note: Omit<Note, "id">) {
    const n = { ...note, id: crypto.randomUUID() };
    this.#notes.forEach((f) => f(n));
  }
  #onTop(): Parcel[] {
    return [...this.#landed.map((l) => l.parcel), ...(this.#outbox?.waiting ?? [])];
  }
  /** The first screen, with what this person just did already on it. */
  home(): Home | undefined {
    const h = this.#state.home.value;
    return h && overHome(h, this.#onTop());
  }
  month(id: string): Month | undefined {
    const h = this.home();
    return h && overMonth(this.#state.months[id]?.value, h, id, this.#onTop(), this.typist.pending);
  }

  day(id: string): Day | undefined {
    const h = this.home();
    const all = this.#onTop();
    const words = all.flatMap((p) => (p.door === "next_type" ? (p.args.p_ops as Op[]) : []));
    const typing = [...words, ...this.typist.pending];
    return h && overDay(this.#state.days[id]?.value, id, h, dayPresses(all), typing);
  }

  /** What the studio keeps under one name, with what was just pressed on it. */
  list<T extends List>(what: string): T | undefined {
    const value = this.#state.lists[what]?.value as T | undefined;
    return value && overList(value, this.#onTop());
  }

  // ---------- starting and leaving ----------
  start(): () => void {
    const back = () => {
      if (document.visibilityState === "hidden") return this.typist.flush();
      this.#outbox?.kick();
      void this.refresh();
    };
    const away = () => this.typist.flush();
    document.addEventListener("visibilitychange", back);
    window.addEventListener("online", back);
    window.addEventListener("pagehide", away);
    this.#offs.push(
      () => document.removeEventListener("visibilitychange", back),
      () => window.removeEventListener("online", back),
      () => window.removeEventListener("pagehide", away),
      this.wire.onWho((id) => void this.#become(id)),
    );
    void this.wire.who().then((id) => this.#become(id));
    return () => {
      this.typist.flush();
      this.#offs.splice(0).forEach((f) => f());
      this.#close();
    };
  }
  #close() {
    this.#hearing.forEach((off) => off());
    this.#hearing.clear();
    this.#outbox?.close();
    this.#outbox = null;
    this.#shelf = null;
    this.#landed = [];
    this.#reading.clear();
  }
  /** Somebody signed in, or out. One at a time: the second waits until the first is settled. */
  #become(id: string | null): Promise<void> {
    return (this.#turn = this.#turn.then(async () => {
      if (id === this.#person && this.#state.phase !== "starting") return;
      this.typist.flush();
      this.#close();
      this.#person = id;
      if (!id) return this.#set({ ...NOTHING, phase: "out" });
      const shelf = await (this.o.shelf ?? openShelf)(id);
      this.#shelf = shelf;
      const outbox = new Outbox(shelf, {
        name: `gecko-next-${id}`,
        pause: this.o.pause,
        send: async (p) => {
          // What one person did never goes out under another name.
          if ((await this.wire.who()) !== id) throw new Refused("sign_in");
          return this.wire.call(p.door, p.args);
        },
        changed: () => {
          if (this.#outbox !== outbox) return;
          const waiting = outbox.waiting.filter((p) => p.door !== "next_problem").length;
          this.#set({ waiting, silent: outbox.silent });
        },
        landed: (x) => this.#outbox === outbox && this.#landing(x),
      });
      this.#outbox = outbox;
      const home = await shelf.kept<Copy<Home>>("home").catch(() => undefined);
      this.#set({ ...NOTHING, phase: "in", home: home ?? {} });
      await outbox.start();
      void this.refresh();
    }));
  }
  /** Signs out on this device. What was seen is forgotten, what still waits is kept for the next time. */
  async leave(): Promise<void> {
    if (this.looking) return this.#tell({ kind: "refused", what: "only_looking" });
    await this.forget();
    await this.wire.leave();
  }
  async forget(): Promise<void> {
    this.typist.flush();
    await this.#shelf?.forget().catch(() => {});
  }

  // ---------- reading ----------
  /** A screen says which month it shows, which day ("day <id>"), or which list ("list <name>"). */
  look(id: string): () => void {
    this.#open.add(id);
    void this.#look(id);
    return () => {
      this.#open.delete(id);
      if (this.#landed.length) this.#clear(id);
    };
  }
  async #look(id: string) {
    const now = () => this.#copy(id);
    if (!now()?.value) {
      const kept = await this.#shelf
        ?.kept<Copy<Month & Day & List>>(shelfName(id))
        .catch(() => undefined);
      // "No signal" can come back faster than the device finds its own copy. A no from the server stands.
      const trouble = now()?.trouble;
      if (kept && !now()?.value && (!trouble || trouble === "offline"))
        this.#put(id, { ...kept, trouble });
    }
    if (this.#state.phase === "in") await this.#read(id);
  }
  async refresh(): Promise<void> {
    if (this.#state.phase !== "in") return;
    await Promise.all([this.#read("home"), ...[...this.#open].map((id) => this.#read(id))]);
  }
  #copy(what: string): Copy<Month | Day | List> | undefined {
    if (isList(what)) return this.#state.lists[what.slice(5)];
    return isDay(what) ? this.#state.days[what.slice(4)] : this.#state.months[what];
  }
  #put(what: string, copy: Copy<unknown>) {
    const { days, months, lists } = this.#state;
    if (isList(what)) this.#set({ lists: { ...lists, [what.slice(5)]: copy as Copy<List> } });
    else if (isDay(what)) this.#set({ days: { ...days, [what.slice(4)]: copy as Copy<Day> } });
    else this.#set({ months: { ...months, [what]: copy as Copy<Month> } });
  }
  /** One question at a time about the same thing. Asked again meanwhile: it asks once more when the first is back. */
  #read(what: string): Promise<void> {
    const now = this.#reading.get(what);
    if (now) {
      now.again = true;
      return now.run;
    }
    const entry = { again: false, run: Promise.resolve() };
    entry.run = (async () => {
      do {
        entry.again = false;
        await this.#ask(what);
      } while (entry.again && this.#reading.get(what) === entry);
      if (this.#reading.get(what) === entry) this.#reading.delete(what);
    })();
    this.#reading.set(what, entry);
    return entry.run;
  }
  async #ask(what: string): Promise<void> {
    const person = this.#person;
    const asked = ++this.#reads;
    // A month opened here and not sent yet: the server has never heard of it.
    if (what !== "home" && this.#unsent(what)) return;
    try {
      if (what === "home") {
        const value = await this.wire.call<Home>("next_home");
        if (this.#person !== person) return;
        this.#set({ home: { value, at: Date.now() } });
        this.#listen(value);
      } else {
        const value = isList(what)
          ? await this.wire.call<List>("next_list", { p_what: what.slice(5) })
          : isDay(what)
            ? await this.wire.call<Day>("next_day", { p_day: what.slice(4) })
            : await this.wire.call<Month>("next_month", { p_month: what });
        if (this.#person !== person) return;
        this.#put(what, { value, at: Date.now() });
      }
      this.#clear(what, asked);
      const copy = what === "home" ? this.#state.home : this.#copy(what);
      void this.#shelf?.keep(what === "home" ? "home" : shelfName(what), copy).catch(() => {});
    } catch (e) {
      if (this.#person !== person) return;
      const trouble = e instanceof Offline ? "offline" : e instanceof Refused ? e.code : "broken";
      if (trouble === "broken" || (e instanceof Refused && !isKnown(e.code))) this.report(e);
      if (what === "home") this.#set({ home: { ...this.#state.home, trouble } });
      // Not theirs any more, or never was: nothing of it stays on the screen.
      else this.#put(what, trouble === "offline" ? { ...this.#copy(what), trouble } : { trouble });
    }
  }
  #unsent = (id: string) =>
    (this.#outbox?.waiting ?? []).some(({ args: { p_what: what, p_on: on, p_data } }) =>
      isDay(id)
        ? what === "day" &&
          on === id.slice(4) &&
          !this.#state.home.value?.days?.some((d) => d.id === on)
        : (what === "month" && on === id) ||
          (what === "offer_paid" && (p_data as { month: string }).month === id),
    );
  /** A copy asked for after a press landed has that press in it. Once every open screen has one, the press can go. */
  #clear(what: string, asked = Infinity) {
    this.#landed = this.#landed.filter((l) => {
      if (asked > l.reads) l.needs.delete(what);
      return l.needs.size > 0;
    });
    this.#set({});
  }

  // ---------- the live line ----------
  #listen(home: Home) {
    const side = home.me?.side;
    const wanted = new Set(side ? home.brands.map((b) => `g:${b.id}:${side}`) : []);
    // What belongs to no brand, or to all of them.
    if (home.me?.role === "founder" || home.me?.role === "producer") wanted.add("g:leads:gecko");
    for (const [topic, off] of this.#hearing)
      if (!wanted.has(topic)) {
        off();
        this.#hearing.delete(topic);
      }
    for (const topic of wanted) {
      if (this.#hearing.has(topic)) continue;
      const brand = topic.split(":")[1];
      this.#hearing.set(
        topic,
        this.wire.hear(
          topic,
          (n) => {
            const seen = this.#state.home.value?.brands.find((b) => b.id === brand)?.n ?? 0;
            if (n > seen) void this.refresh();
          },
          // Whatever was said before the line was up, nobody heard.
          () => void this.refresh(),
        ),
      );
    }
  }

  // ---------- changing ----------
  /** One press. Shown at once, sent when it can be, counted once. */
  press(what: string, on: string, data: Record<string, unknown> = {}, seen?: string) {
    this.typist.flush(); // the words come before the press that is about them
    const id = crypto.randomUUID();
    return {
      id,
      answer: this.#add(
        "next_press",
        { p_id: id, p_what: what, p_on: on, p_seen: seen ?? null, p_data: data },
        id,
      ),
    };
  }
  #hand(ops: Op[]) {
    const id = crypto.randomUUID();
    void this.#add("next_type", { p_id: id, p_ops: ops }, id).catch(() => {});
  }
  #add(door: Parcel["door"], args: Parcel["args"], id: string): Promise<unknown> {
    if (this.looking && door !== "next_problem") {
      this.#tell({ kind: "refused", what: "only_looking" });
      const no = Promise.reject(new Refused("only_looking"));
      no.catch(() => {}); // said already, for whoever doesn't wait for the answer
      return no;
    }
    if (!this.#outbox) return Promise.reject(new Refused("sign_in"));
    if (door !== "next_problem")
      this.#trail = [
        ...this.#trail.slice(-19),
        { what: String(args.p_what ?? "type"), at: Date.now() },
      ];
    const answer = this.#outbox.add({ id, door, args, at: Date.now() });
    this.#set({});
    return answer;
  }
  #landing({ parcel, refused }: Outcome) {
    if (parcel.door === "next_problem") return;
    if (refused) {
      this.#tell({ kind: "refused", what: isKnown(refused) ? refused : "broken" });
      if (!isKnown(refused)) this.report(new Refused(refused));
    } else
      this.#landed.push({
        parcel,
        reads: this.#reads,
        needs: new Set(["home", ...this.#open]),
      });
    void this.refresh();
  }
  say(what: string, name?: string, undo?: () => void) {
    if (this.looking) return; // nothing was done
    this.#tell({ kind: "done", what, name, undo });
  }
  async begin(name: string): Promise<void> {
    await this.wire.call("next_begin", { p_name: name });
    await this.refresh();
  }

  /**
   * A page broke, and somebody tries again. If what broke it was a copy kept here, trying again with the same copy would break
   * it again: the copies go, and come fresh. Without signal they stay, because they are all there is. What waits always stays.
   */
  async fresh(): Promise<void> {
    if (this.#state.silent || this.#state.home.trouble === "offline") return;
    this.typist.flush();
    await this.#shelf?.forget().catch(() => {});
    this.#set({ months: {}, days: {}, lists: {} });
    await this.refresh();
  }

  /** Something broke. It says so itself: what, where, and the presses before it. Never the words on the page. */
  report(e: unknown): void {
    const what = e instanceof Error ? `${e.name}: ${e.message}` : String(e);
    const id = crypto.randomUUID();
    const data = {
      page: (this.o.page ?? (() => location.pathname))(),
      what: what.slice(0, 1000),
      presses: this.#trail,
      device: navigator.userAgent,
    };
    void this.#add("next_problem", { p_id: id, p_data: data }, id).catch(() => {});
  }
}

export function useStore(store: Store): State {
  return useSyncExternalStore(store.subscribe, store.get, store.get);
}
