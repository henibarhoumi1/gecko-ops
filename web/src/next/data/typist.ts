/** One change to one line, or to what surrounds a reel. Without `line` it is about the reel itself. */
export interface Op {
  line?: string;
  reel: string;
  base?: number;
  text?: string;
  kind?: string;
  pos?: string;
  gone?: boolean;
  about?: Record<string, unknown>;
  [key: string]: unknown;
}

/**
 * Gathers keystrokes and hands them over 600 ms after the last one, as one write. What was typed on a line since the last
 * hand-over is one change: the newest words, on top of the revision the person started from.
 */
export class Typist {
  #ops = new Map<string, Op>();
  #timer: ReturnType<typeof setTimeout> | undefined;

  constructor(
    private hand: (ops: Op[]) => void,
    private wait = 600,
  ) {}

  type(op: Op): void {
    const key = op.line ?? `reel ${op.reel}`;
    const before = this.#ops.get(key);
    const about = before?.about || op.about ? { ...before?.about, ...op.about } : undefined;
    this.#ops.delete(key); // the last line touched goes last
    this.#ops.set(key, {
      ...before,
      ...op,
      ...(before?.base !== undefined && { base: before.base }),
      ...(about && { about }),
    });
    clearTimeout(this.#timer);
    this.#timer = setTimeout(() => this.flush(), this.wait);
  }

  /** Now: before a press, and when the page goes away. */
  flush(): void {
    clearTimeout(this.#timer);
    if (!this.#ops.size) return;
    const ops = [...this.#ops.values()];
    this.#ops.clear();
    // A new line needs its reel to be there first. One write holds 500 changes at most.
    ops.sort((a, b) => Number(a.line !== undefined) - Number(b.line !== undefined));
    for (let i = 0; i < ops.length; i += 500) this.hand(ops.slice(i, i + 500));
  }
}
