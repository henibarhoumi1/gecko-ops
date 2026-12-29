import type { About, Cut, Final, FullReel, GivenLine, Item, Line, Shown, Side } from "./types";
import type { Op } from "./typist";
import { changes } from "../write/page";

const byPlace = (a: { pos?: string; id: string }, b: { pos?: string; id: string }) =>
  (a.pos ?? "") < (b.pos ?? "") || (a.pos === b.pos && a.id < b.id) ? -1 : 1;
const inOrder = (lines: Line[]) =>
  [...lines].sort((a, b) => (a.kind === "title" ? -1 : b.kind === "title" ? 1 : byPlace(a, b)));
const merged = (a: About, b: Record<string, unknown> = {}): About =>
  Object.fromEntries(Object.entries({ ...a, ...b }).filter(([, x]) => x !== null)) as About;

const blankReel = (op: Op): FullReel => ({
  id: op.reel,
  kind: (op.kind as FullReel["kind"]) ?? "reel",
  title: "",
  step: "idea",
  stand: "making",
  turn: "gecko",
  scope: null,
  since: new Date().toISOString(),
  table: null,
  if_done: false,
  given: null,
  agreed: null,
  fixed: 0,
  items: [],
  lines: [],
});

/** What typing looks like before the server has answered: the same thing g.write will do. */
export function typed(reels: FullReel[], month: string, ops: readonly Op[]): FullReel[] {
  const all = new Map(reels.map((r) => [r.id, r]));
  const holds = (line: string) =>
    [...all.values()].find((r) => r.lines?.some((l) => l.id === line))?.id;
  for (const op of ops) {
    if (!op.line) {
      if (!all.has(op.reel) && op.month !== month) continue;
      const r = all.get(op.reel) ?? blankReel(op);
      const next = { ...r };
      for (const k of ["pos", "format", "seconds", "job", "code"] as const)
        if (k in op) Object.assign(next, { [k]: op[k] });
      all.set(r.id, next);
      continue;
    }
    const from = holds(op.line);
    const to = from && !op.moves ? from : op.reel;
    const target = all.get(to);
    if (!target?.lines) continue;
    const before = from ? all.get(from)!.lines!.find((l) => l.id === op.line)! : undefined;
    const line: Line = {
      id: op.line,
      kind:
        before?.kind === "title" ? "title" : ((op.kind as Line["kind"]) ?? before?.kind ?? "say"),
      text: op.text ?? before?.text ?? "",
      pos: op.pos ?? before?.pos ?? "m",
      about: merged(before?.about ?? {}, op.about),
      rev: before?.rev ?? 0,
      also: before?.also,
    };
    if (from)
      all.set(from, {
        ...all.get(from)!,
        lines: all.get(from)!.lines!.filter((l) => l.id !== op.line),
      });
    if (op.gone && line.kind !== "title") continue;
    all.set(to, { ...all.get(to)!, lines: inOrder([...all.get(to)!.lines!, line]) });
  }
  return [...all.values()]
    .map((r) =>
      r.lines ? { ...r, title: r.lines.find((l) => l.kind === "title")?.text ?? "" } : r,
    )
    .sort(byPlace);
}

type Press = { p_what: string; p_on: string; p_data: Record<string, unknown> };
const page = (r: FullReel, scope: unknown): GivenLine[] =>
  (r.lines ?? [])
    .filter(
      (l) =>
        l.kind !== "note" &&
        !/^ *$/.test(l.text) &&
        (scope !== "idea" || ["title", "idea", "hook"].includes(l.kind)),
    )
    .map(({ id, kind, text }) => ({ id, kind, text }));
const ROAD: Record<FullReel["kind"], FullReel["step"][]> = {
  reel: ["idea", "script", "shoot", "edit", "ready", "live"],
  carousel: ["idea", "script", "edit", "ready", "live"],
  photos: ["idea", "shoot", "edit", "ready", "live"],
};

/** Two versions that show the same files. */
const alike = (a: Shown, b: Shown) =>
  (a.file ?? null) === (b.file ?? null) &&
  (a.b?.file ?? null) === (b.b?.file ?? null) &&
  (a.files ?? []).map((f) => f.id).join() === (b.files ?? []).map((f) => f.id).join();
const latest = (r: FullReel, cut: Cut) => ({
  cut,
  cuts: [cut, ...(r.cuts ?? []).filter((c) => c.v !== cut.v)],
});

/** What a press on a reel looks like before the server has answered. Only what a screen shows at once; the server decides. */
export function pressed(reels: FullReel[], press: Press, side: Side): FullReel[] {
  const { p_what: what, p_on: on, p_data: d } = press;
  if (what === "drop") return reels.filter((r) => r.id !== on);
  return reels.map((r) => {
    if (r.id !== on) return r;
    // The copy underneath may have this press in it already: then it says so, and there is nothing to add.
    if ((what === "yes" || what === "answer") && r.stand !== "sent") return r;
    const film = r.step === "edit" || r.step === "ready";
    // From the edit on, a press is about the video. The words were agreed long before, and stay.
    const after = (step: FullReel["step"], stand: FullReel["stand"], turn: FullReel["turn"]) => ({
      ...r,
      step,
      stand,
      turn,
      items: [],
    });
    if (film)
      switch (what) {
        case "send":
          if (r.cut?.given && alike(r.cut, d.content as Shown)) return r;
          return {
            ...after("edit", "sent", "client"),
            ...latest(r, {
              ...(d.content as Shown),
              v: r.cut?.given === false ? r.cut.v : (r.cut?.v ?? 0) + 1,
              at: new Date().toISOString(),
              given: true,
            }),
          };
        case "take_back":
          return {
            ...after("edit", "making", "gecko"),
            ...(r.cut && latest(r, { ...r.cut, given: false })),
          };
        case "yes":
          return after("ready", "making", "gecko");
        case "deliver":
          return {
            ...after("ready", "sent", "client"),
            final: d.content as Final,
          };
        case "posted":
          return after("live", "making", "nobody");
        case "answer": {
          const at = new Date().toISOString();
          type Sent = { id: string; spot: number | null; line?: string | null; text: string };
          const said = (d.items as Sent[]).map(({ id, spot, line, text }) => ({
            ...{ id, spot, on: line ?? null, text, at, v: r.cut?.v ?? 0 },
            ...{ state: "open" as const, who: "", mine: true },
          }));
          return { ...after("edit", "change", "gecko"), notes: [...said, ...(r.notes ?? [])] };
        }
        case "handle":
          return {
            ...r,
            notes: r.notes?.map((n) =>
              n.id === d.item ? { ...n, state: d.how as "taken" | "left" } : n,
            ),
          };
      }
    if (what === "already")
      return film || r.step === "live"
        ? r
        : { ...after("edit", "making", "gecko"), given: null, scope: null, if_done: false };
    if (what === "filmed") return r.step !== "shoot" ? r : after("edit", "making", "gecko");
    const agree = (given: GivenLine[] | null): FullReel => ({
      ...r,
      step: ROAD[r.kind][ROAD[r.kind].indexOf(r.step) + 1] ?? r.step,
      stand: "making",
      turn: "gecko",
      scope: null,
      agreed: given,
      given: null,
      items: [],
      if_done: false,
    });
    switch (what) {
      case "send":
      case "ask_again": {
        const all = d.scope === "all";
        return {
          ...r,
          step: all ? "script" : "idea",
          stand: "sent",
          turn: side === "gecko" ? "client" : "gecko",
          scope: all ? "all" : "idea",
          given: page(r, d.scope),
          items: [],
          if_done: false,
        };
      }
      case "take_back":
        return { ...r, stand: "making", turn: side, scope: null, given: null };
      case "yes":
        return agree(r.given);
      // They said yes, and want something else before it's filmed. It goes back to where its words are written.
      case "reopen":
        return {
          ...r,
          step: r.kind === "photos" ? "idea" : "script",
          stand: "change",
          turn: "gecko",
          given: r.agreed,
          agreed: null,
          if_done: !!d.if_done,
          items: (d.items as Omit<Item, "state">[]).map((i) => ({ ...i, state: "open" })),
        };
      case "answer":
        return {
          ...r,
          stand: "change",
          turn: side === "gecko" ? "client" : "gecko",
          if_done: !!d.if_done,
          items: (d.items as Omit<Item, "state">[]).map((i) => ({ ...i, state: "open" })),
        };
      case "handle": {
        const item = r.items.find((i) => i.id === d.item);
        if (!item) return r;
        const state = d.how as Item["state"];
        const takes = item.kind === "words" && state === "taken";
        const next: FullReel = {
          ...r,
          items: r.items.map((i) => (i === item ? { ...i, state } : i)),
          lines:
            r.lines?.map((l) => (takes && l.id === item.line ? { ...l, text: item.text } : l)) ??
            null,
        };
        // "Yes, with my changes": they are in, and nothing else moved. That is their yes, with nobody pressing twice.
        if (
          !r.if_done ||
          !r.given ||
          next.items.some((i) => i.state === "open" || i.state === "left")
        )
          return next;
        const asked = new Set(next.items.map((i) => i.line));
        const now = page(next, r.scope);
        const others = [...changes(r.given, now)].filter((x) => !asked.has(x));
        return asked.has(null) || !others.length ? agree(now) : next;
      }
      case "close":
        return agree(page(r, r.scope));
      case "fix":
        return { ...r, agreed: page(r, r.kind === "photos" ? "idea" : "all"), fixed: r.fixed + 1 };
      default:
        return r;
    }
  });
}
