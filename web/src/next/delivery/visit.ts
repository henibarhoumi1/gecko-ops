import { Refused } from "../data/wire";

// How a visit to a delivery is followed: when it was opened, how long the page was in front of them, and what they played or
// opened. The page itself knows nothing about it. Whatever goes wrong in here stays in here: a video plays with or without it.

/** What was started or opened. `sec` and `part` are a video's: seconds played, and how much of it that covers, out of 100. */
export interface Touched {
  n: number;
  sec: number;
  part: number;
  /** They pressed play and it never started. */
  bad: boolean;
}
export interface Device {
  kind: "phone" | "tablet" | "computer";
  system: string;
  /** Empty: a page inside some app. */
  browser: string;
  /** What an Android phone calls itself. An iPhone doesn't say which one it is. */
  model: string;
  w: number;
  h: number;
}
/** A visit as it stands. It is sent whole each time, so a lost one is made good by the next. */
export interface VisitNow {
  stay: number;
  /** How many times this browser had this delivery open, this one counted. 0: it can't remember. */
  nth: number;
  device: Device;
  items: Record<string, Touched>;
}

/** Away for longer than this, and coming back is a new visit. */
export const GAP = 30 * 60_000;
/** Nothing touched and nothing playing for this long: the page is open, but nobody is there. */
export const IDLE = 3 * 60_000;
const TICK = 1000;
const TELL = 15_000;

interface Follow {
  code: string;
  /** Says no when this visit doesn't count. `going`: the page may be gone the moment this returns. */
  send(id: string, visit: VisitNow, going: boolean): Promise<boolean>;
  device: Device;
}
interface Kept {
  id: string;
  /** The last moment somebody was there. */
  alive: number;
  nth: number;
  stay: number;
  items: Record<string, Touched>;
}

/** Follows whoever is on this page until it is told to stop. What can be played or opened carries its name in `data-item`. */
export function follow({ code, send, device }: Follow): () => void {
  const HERE = `gecko-visit-${code}`;
  const TIMES = `gecko-visits-${code}`;
  let v: Kept | undefined;
  let over = false;
  let changed = false;
  let told = 0;
  let noes = 0;
  let last = Date.now();
  let touched = last;
  /** The seconds of each video that were played in this visit. */
  let played = new Map<string, Set<number>>();
  /** For each player on the page: where it was, and whether it has started. */
  const players = new WeakMap<Element, { at: number; on: boolean }>();

  const shown = () => document.visibilityState === "visible";
  const read = (box: () => Storage, name: string) => {
    try {
      return box().getItem(name);
    } catch {
      return null; // storage is closed
    }
  };
  const write = (box: () => Storage, name: string, value: string) => {
    try {
      box().setItem(name, value);
    } catch {
      // the visit is told all the same, only a refresh counts as a new one
    }
  };
  const tab = () => sessionStorage;
  const browser = () => localStorage;

  const tell = (going = false) => {
    if (!v || over) return;
    const mine = v;
    changed = false;
    told = Date.now();
    write(tab, HERE, JSON.stringify(mine));
    const now = { stay: Math.round(mine.stay), nth: mine.nth, device, items: mine.items };
    send(mine.id, structuredClone(now), going).then(
      (counted) => {
        noes = 0;
        if (counted) write(browser, TIMES, String(mine.nth));
        else stop();
      },
      (e) => {
        // No signal, or a server that stumbled: the next one says it all again. One that keeps saying no is left alone.
        if (e instanceof Refused && (e.code === "not_ready" || ++noes >= 5)) stop();
        else changed = true;
      },
    );
  };
  /** The visit this moment belongs to. After a long time away it is another one. */
  const now = () => {
    const t = Date.now();
    if (v && t - v.alive < GAP) return v;
    const nth = Number(read(browser, TIMES) ?? 0) + 1;
    v = {
      id: crypto.randomUUID(),
      alive: t,
      nth: Number.isFinite(nth) ? nth : 0,
      stay: 0,
      items: {},
    };
    write(browser, TIMES, String(v.nth - 1));
    if (read(browser, TIMES) === null) v.nth = 0;
    played = new Map();
    tell();
    return v;
  };
  const item = (id: string) => (now().items[id] ??= { n: 0, sec: 0, part: 0, bad: false });

  const tick = () => {
    const t = Date.now();
    const gone = t - last;
    last = t;
    if (!shown() || t - touched > IDLE) return;
    const x = now();
    x.alive = t;
    // A computer that slept in between wasn't watched.
    x.stay += Math.min(gone, 3 * TICK) / 1000;
    changed = true;
    if (t - told >= TELL) tell();
  };
  const leave = () => {
    tick();
    if (v && changed) tell(true);
  };
  const come = () => {
    if (!shown()) return leave();
    last = touched = Date.now();
    now();
    changed = true;
  };
  const touch = () => {
    if (Date.now() - touched > IDLE) last = Date.now();
    touched = Date.now();
  };

  const film = (e: Event) => {
    const el = e.target;
    if (!(el instanceof HTMLVideoElement) || !el.dataset.item) return null;
    const id = el.dataset.item;
    let p = players.get(el);
    if (!p) players.set(el, (p = { at: el.currentTime, on: false }));
    return { el, id, p };
  };
  const plays = (e: Event) => {
    const f = film(e);
    if (!f) return;
    touch();
    f.p.at = f.el.currentTime;
    if (f.p.on) return; // after a pause it goes on: that is the same time
    f.p.on = true;
    const x = item(f.id);
    x.n++;
    x.bad = false;
    tell();
  };
  const runs = (e: Event) => {
    const f = film(e);
    if (!f?.p.on) return;
    const { currentTime: at, duration } = f.el;
    const from = f.p.at;
    f.p.at = at;
    // A jump to another place isn't watching.
    if (at <= from || at - from > 2) return;
    touched = Date.now();
    const x = item(f.id);
    x.sec = Math.round((x.sec + at - from) * 100) / 100;
    let seen = played.get(f.id);
    if (!seen) played.set(f.id, (seen = new Set()));
    const all = Math.floor(duration) || 0;
    for (let s = Math.floor(from); s < at; s++) if (s < all) seen.add(s);
    if (all) x.part = Math.max(x.part, Math.min(100, Math.round((100 * seen.size) / all)));
    changed = true;
  };
  const ends = (e: Event) => {
    const f = film(e);
    if (!f) return;
    runs(e);
    f.p.on = false; // from the start again is another time
    tell();
  };
  const fails = (e: Event) => {
    const f = film(e);
    if (!f || f.p.on) return;
    const x = item(f.id);
    if (x.n) return;
    x.bad = true;
    tell();
  };
  const opens = (e: Event) => {
    touch();
    const el = e.target instanceof Element ? e.target.closest<HTMLElement>("[data-item]") : null;
    if (!el || el instanceof HTMLVideoElement || (e as MouseEvent).button > 1) return;
    item(el.dataset.item!).n++;
    tell();
  };

  // Caught on their way down: a video's own events don't come back up. None of them can hold the page or break it.
  const safe = (work: (e: Event) => void) => (e: Event) => {
    if (over) return;
    try {
      work(e);
    } catch {
      // one thing that wasn't counted, and a page that goes on
    }
  };
  const begin = safe(come);
  const all: [EventTarget, string, (e: Event) => void][] = [
    ...(["pointerdown", "pointermove", "keydown", "touchmove", "wheel", "scroll"] as const).map(
      (x): [EventTarget, string, (e: Event) => void] => [document, x, safe(touch)],
    ),
    [document, "visibilitychange", begin],
    [window, "pagehide", safe(leave)],
    [document, "playing", safe(plays)],
    [document, "timeupdate", safe(runs)],
    [document, "ended", safe(ends)],
    [document, "error", safe(fails)],
    [document, "click", safe(opens)],
    [document, "auxclick", safe(opens)],
  ];
  const often = setInterval(safe(tick) as () => void, TICK);
  function stop() {
    over = true;
    clearInterval(often);
    for (const [at, what, f] of all) at.removeEventListener(what, f, true);
  }
  for (const [at, what, f] of all) at.addEventListener(what, f, { capture: true, passive: true });

  // A refresh, or a phone that threw the page away while they were elsewhere: the same visit goes on.
  try {
    const had = JSON.parse(read(tab, HERE) ?? "null") as Kept | null;
    if (had?.id && had.items && Date.now() - had.alive < GAP) v = had;
  } catch {
    // written by something else
  }
  if (shown()) begin(new Event("begin"));
  return () => {
    if (over) return;
    safe(leave)(new Event("end"));
    stop();
  };
}

/** What a browser says of itself. Nothing of who holds it. */
export function deviceOf(
  {
    userAgent: ua,
    maxTouchPoints: touch = 0,
  }: Pick<Navigator, "userAgent"> & {
    maxTouchPoints?: number;
  },
  size: { width: number; height: number },
): Device {
  const is = (x: RegExp) => x.test(ua);
  const pad = is(/iPad/) || (is(/Macintosh/) && touch > 1);
  const system = pad
    ? "iPadOS"
    : is(/iPhone|iPod/)
      ? "iOS"
      : is(/Android/)
        ? "Android"
        : is(/Windows/)
          ? "Windows"
          : is(/CrOS/)
            ? "ChromeOS"
            : is(/Macintosh|Mac OS X/)
              ? "macOS"
              : is(/Linux|X11/)
                ? "Linux"
                : "";
  const kind =
    pad || (system === "Android" && !is(/Mobile/))
      ? "tablet"
      : system === "iOS" || system === "Android" || is(/Mobile/)
        ? "phone"
        : "computer";
  const model = /Android [\d.]+; ([^;)]+?)(?: Build\/[^;)]*)?[;)]/.exec(ua)?.[1]?.trim() ?? "";
  return {
    ...{ kind, system },
    browser: BROWSERS.find(([, x]) => is(x))?.[0] ?? "",
    model: /^(K|wv|U|Mobile|Tablet)$/.test(model) ? "" : model,
    ...{ w: Math.round(size.width), h: Math.round(size.height) },
  };
}
// The order matters: most of them also say they are Chrome, or Safari.
const BROWSERS: [string, RegExp][] = [
  ["Instagram", /Instagram/],
  ["Messenger", /FBAN\/Messenger|FB_IAB\/(Messenger|Orca)/],
  ["Facebook", /FBAN|FBAV|FB_IAB/],
  ["WhatsApp", /WhatsApp/],
  ["TikTok", /musical_ly|BytedanceWebview|TikTok/],
  ["LinkedIn", /LinkedInApp/],
  ["Telegram", /Telegram/],
  ["Snapchat", /Snapchat/],
  ["Google", /\bGSA\//],
  ["Samsung Internet", /SamsungBrowser/],
  ["Edge", /Edg(e|A|iOS)?\//],
  ["Opera", /OPR\/|OPiOS|Opera/],
  ["Firefox", /Firefox\/|FxiOS/],
  ["", /; wv\)/],
  ["Chrome", /Chrome\/|CriOS/],
  ["Safari", /Version\/.*Safari/],
];

/** Newer versions of Chrome hide the phone's own name, and say it when they are asked. */
export async function modelOf(n: Navigator): Promise<string> {
  const more = (n as { userAgentData?: { getHighEntropyValues(x: string[]): Promise<object> } })
    .userAgentData;
  const { model = "" } = ((await more?.getHighEntropyValues(["model"]).catch(() => ({}))) ??
    {}) as { model?: string };
  return model;
}
