// Where a line stands between its neighbours: a short text that sorts after one and before the other, so moving one line
// never renumbers the rest.
const D = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
const digit = (s: string, i: number) => Math.max(0, D.indexOf(s[i]!));

/** Something that sorts after `a` and before `b`. Without `b`, after `a`. */
export function between(a = "", b?: string): string {
  let out = "";
  let end = b;
  for (let i = 0; ; i++) {
    const lo = i < a.length ? digit(a, i) : 0;
    const hi = end !== undefined && i < end.length ? digit(end, i) : D.length;
    if (hi - lo > 1) return out + D[(lo + hi) >> 1];
    out += D[lo];
    if (hi > lo) end = undefined;
  }
}

export interface Placed {
  id: string;
  /** Where it stood before, if it had a place. */
  pos?: string;
}
const after = (a: Placed, b: Placed) => a.pos! > b.pos! || (a.pos === b.pos && a.id > b.id);

/** New places for the lines that moved or are new. As few as possible: the longest run already in order stays. */
export function places(list: Placed[]): Map<string, string> {
  const had = list.filter((x) => x.pos !== undefined);
  const best: { run: Placed[] }[] = [];
  for (const [i, x] of had.entries()) {
    let run: Placed[] = [];
    for (let j = 0; j < i; j++)
      if (best[j]!.run.length > run.length && after(x, had[j]!)) run = best[j]!.run;
    best.push({ run: [...run, x] });
  }
  const stay = new Set(
    best.reduce((a, b) => (b.run.length > a.length ? b.run : a), [] as Placed[]),
  );
  const out = new Map<string, string>();
  let last = "";
  list.forEach((x, i) => {
    if (stay.has(x)) return void (last = x.pos!);
    const next = list.slice(i + 1).find((y) => stay.has(y) && y.pos! > last)?.pos;
    last = between(last, next);
    out.set(x.id, last);
  });
  return out;
}
