import { Refused } from "./wire";
import type { Parcel, Shelf } from "./shelf";

/** What the server gives back for typing: the revision each line may now be said to be at. */
type Revisions = { lines?: Record<string, number> } | null;
type Op = { line?: string; base?: number };

export interface Outcome {
  parcel: Parcel;
  answer?: unknown;
  refused?: string;
}

interface Options {
  send: (parcel: Parcel) => Promise<unknown>;
  /** Told when something enters, lands or is refused. */
  changed: () => void;
  landed: (outcome: Outcome) => void;
  /** Waits before asking again. The robots pass their own. */
  pause?: (ms: number, wake: AbortSignal) => Promise<void>;
  name?: string;
}

const sleep = (ms: number, wake: AbortSignal) =>
  new Promise<void>((go) => {
    const t = setTimeout(go, ms);
    wake.addEventListener("abort", () => (clearTimeout(t), go()), { once: true });
  });

/**
 * Presses and words on their way out. Each one is written on the device first, shown at once, then sent in order, one at a
 * time. No answer: it goes again with the same id, and the server counts it once. A no takes it out and says why.
 */
export class Outbox {
  #waiting: Parcel[] = [];
  #answers = new Map<string, { yes: (x: unknown) => void; no: (e: Error) => void }>();
  #running: Promise<void> | null = null;
  #nudge = new AbortController();
  #closed = false;
  #tabs: BroadcastChannel | null = null;
  #writing: Promise<unknown> = Promise.resolve();
  /** True while the last try got no answer. */
  silent = false;

  constructor(
    private shelf: Shelf,
    private o: Options,
  ) {
    // Another tab of the same person can send what this one wrote. It says so here.
    if (o.name && typeof BroadcastChannel !== "undefined") {
      this.#tabs = new BroadcastChannel(o.name);
      this.#tabs.onmessage = (m: MessageEvent<Outcome | "new">) => {
        if (m.data === "new") void this.#read();
        else void this.#settle(m.data, false);
      };
    }
  }

  /** Picks up what an earlier visit left behind. */
  async start(): Promise<void> {
    await this.#read();
    this.kick();
  }

  get waiting(): readonly Parcel[] {
    return this.#waiting;
  }

  /** Resolves with the server's answer, whenever it comes. Rejects only when the server says no. */
  add(parcel: Parcel): Promise<unknown> {
    const answer = new Promise<unknown>((yes, no) => this.#answers.set(parcel.id, { yes, no }));
    answer.catch(() => {}); // whoever cares listens; a no is also told through `landed`
    this.#waiting = [...this.#waiting, parcel];
    this.o.changed();
    // One at a time onto the disk, so the order on the disk is the order it was done in.
    this.#writing = this.#writing.then(async () => {
      const placed = await this.shelf.put(parcel).catch(() => parcel);
      this.#waiting = this.#waiting.map((p) => (p.id === parcel.id ? { ...p, n: placed.n } : p));
      // Words can come while the page is closing. They are on the disk by now, and the next visit sends them.
      if (this.#closed) return;
      this.#tabs?.postMessage("new");
      this.kick();
    });
    return answer;
  }

  /** Try now: the signal is back, or the person is. */
  kick(): void {
    this.#nudge.abort();
    this.#nudge = new AbortController();
    if (this.#running || this.#closed) return;
    this.#running = this.#lock(() => this.#drain()).finally(() => {
      this.#running = null;
      if (this.#waiting.some((p) => p.n !== undefined) && !this.#closed) this.kick();
    });
  }

  close(): void {
    this.#closed = true;
    this.#nudge.abort();
    this.#tabs?.close();
  }

  /** Only one tab sends at a time. */
  async #lock(work: () => Promise<void>): Promise<void> {
    if (this.o.name && typeof navigator !== "undefined" && navigator.locks)
      return navigator.locks.request(this.o.name, work);
    return work();
  }

  async #read(): Promise<void> {
    const stored = await this.shelf.queue().catch(() => [] as Parcel[]);
    const known = new Set(stored.map((p) => p.id));
    this.#waiting = [
      ...stored,
      ...this.#waiting.filter((p) => p.n === undefined && !known.has(p.id)),
    ];
    this.o.changed();
  }

  async #drain(): Promise<void> {
    await this.#read();
    for (let tries = 0; !this.#closed; ) {
      const next = this.#waiting.find((p) => p.n !== undefined);
      if (!next) return;
      try {
        const answer = await this.o.send(next);
        tries = 0;
        this.silent = false;
        await this.#settle({ parcel: next, answer }, true);
      } catch (e) {
        if (this.#closed) return;
        if (e instanceof Refused && e.code !== "sign_in") {
          this.silent = false;
          await this.#settle({ parcel: next, refused: e.code }, true);
          continue;
        }
        // No signal, or signed out in the middle: it stays, in its place, and goes again.
        if (!this.silent) {
          this.silent = true;
          this.o.changed();
        }
        await (this.o.pause ?? sleep)(Math.min(30_000, 1000 * 2 ** tries++), this.#nudge.signal);
      }
    }
  }

  async #settle(outcome: Outcome, mine: boolean): Promise<void> {
    const { parcel, answer, refused } = outcome;
    if (mine) {
      // My next words on the same line were typed after these ones: they may say so, and nothing newer.
      const lines = (answer as Revisions)?.lines;
      if (parcel.door === "next_type" && lines) await this.#rebase(lines);
      await this.shelf.drop(parcel.id).catch(() => {});
      this.#tabs?.postMessage(outcome);
    } else if (!this.#waiting.some((p) => p.id === parcel.id)) return;
    this.#waiting = this.#waiting.filter((p) => p.id !== parcel.id);
    this.o.landed(outcome);
    const asked = this.#answers.get(parcel.id);
    this.#answers.delete(parcel.id);
    if (refused) asked?.no(new Refused(refused));
    else asked?.yes(answer);
    this.o.changed();
  }

  async #rebase(lines: Record<string, number>): Promise<void> {
    await this.#writing; // what was typed a moment ago is on the disk too
    for (const p of this.#waiting) {
      if (p.door !== "next_type") continue;
      let touched = false;
      const ops = (p.args.p_ops as Op[]).map((op) => {
        const rev = op.line ? lines[op.line] : undefined;
        if (rev === undefined || (op.base ?? 0) >= rev) return op;
        touched = true;
        return { ...op, base: rev };
      });
      if (!touched) continue;
      p.args = { ...p.args, p_ops: ops };
      if (p.n !== undefined) await this.shelf.set(p).catch(() => {});
    }
  }
}
