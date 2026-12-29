import { Offline, type FileKind, type Wire } from "./wire";

/** A file on its way up, as a screen shows it. */
export interface Upload {
  id: string;
  name: string;
  sent: number;
  total: number;
  /** No signal just now. It carries on by itself. */
  waiting: boolean;
  stop: () => void;
}

/** Somebody pressed Stop. Nothing is wrong, and picking the same file again carries on from there. */
export class Stopped extends Error {}

type Pause = (ms: number, wake: AbortSignal) => Promise<void>;
const sleep: Pause = (ms, wake) =>
  new Promise((go) => {
    const t = setTimeout(go, ms);
    wake.addEventListener("abort", () => (clearTimeout(t), go()), { once: true });
  });

/**
 * Files going up. Each goes in parts, and a part that got lost is all that goes again. The page can close: the same file, picked
 * again within six days, starts from the part it had reached.
 */
export class Uploads {
  #all: Upload[] = [];
  #listeners = new Set<() => void>();
  constructor(
    private wire: Wire,
    private pause: Pause = sleep,
  ) {}

  subscribe = (tell: () => void) => {
    this.#listeners.add(tell);
    return () => void this.#listeners.delete(tell);
  };
  get = () => this.#all;
  #show(id: string, part: Partial<Upload> | null) {
    this.#all = part
      ? this.#all.map((u) => (u.id === id ? { ...u, ...part } : u))
      : this.#all.filter((u) => u.id !== id);
    this.#listeners.forEach((f) => f());
  }

  /** Resolves with the file's id once all of it is there. Throws Refused when the server says no, Stopped when a person does. */
  async send(kind: FileKind, on: string, file: File): Promise<string> {
    const id = crypto.randomUUID();
    const stop = new AbortController();
    const one: Upload = {
      id,
      name: file.name,
      sent: 0,
      total: file.size,
      waiting: false,
      stop: () => stop.abort(),
    };
    this.#all = [...this.#all, one];
    this.#show(id, {});
    try {
      return await this.#run({ id, kind, on, file, stop: stop.signal });
    } finally {
      this.#show(id, null);
    }
  }

  async #run(o: { id: string; kind: FileKind; on: string; file: File; stop: AbortSignal }) {
    const { id, kind, on, file, stop } = o;
    const ask = {
      id,
      kind,
      on,
      name: file.name,
      type: file.type || "application/octet-stream",
      size: file.size,
      mark: String(file.lastModified),
    };
    const halted = new Promise<never>((_, no) =>
      stop.addEventListener("abort", () => no(new Stopped()), { once: true }),
    );
    halted.catch(() => {});
    const or = <T>(work: Promise<T>) => Promise.race([work, halted]);
    for (let tries = 0; ; ) {
      try {
        const going = await or(this.wire.start(ask));
        const landed = new Set(going.parts);
        const size = going.store === "shelf" ? file.size : going.part;
        const count = Math.ceil(file.size / size);
        const weight = (n: number) => Math.min(size, file.size - (n - 1) * size);
        let sent = [...landed].reduce((sum, n) => sum + weight(n), 0);
        this.#show(id, { sent, waiting: false });
        for (let n = 1; n <= count && !going.done; n++) {
          if (landed.has(n)) continue;
          const piece = file.slice((n - 1) * size, n * size, file.type);
          await or(this.wire.part(going, n, piece, (b) => this.#show(id, { sent: sent + b })));
          sent += weight(n);
          tries = 0;
          this.#show(id, { sent, waiting: false });
        }
        if (!going.done) await or(this.wire.done(going));
        return going.id;
      } catch (e) {
        if (!(e instanceof Offline)) throw e;
        this.#show(id, { waiting: true });
        await or(this.pause(Math.min(15_000, 1000 * 2 ** tries++), this.#back()));
      }
    }
  }
  /** The signal is back: no need to wait any longer. */
  #back(): AbortSignal {
    const wake = new AbortController();
    if (typeof window !== "undefined")
      window.addEventListener("online", () => wake.abort(), { once: true });
    return wake.signal;
  }
}
