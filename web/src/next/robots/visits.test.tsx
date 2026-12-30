// Who opened a delivery, for how long, and what they watched: first by itself, with a clock that is moved by hand, then the real
// screens over the real database, on both sides.
import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { Offline, Refused } from "../data/wire";
import { lasting, moment } from "../delivery/delivery";
import { GAP, IDLE, deviceOf, follow, type VisitNow } from "../delivery/visit";
import { codeFor, offerPath } from "../offer/address";
import "../pages/DeliveryPage";
import { LANGS, PEOPLE, aWhile, cleanDevice, stage, visit, type Stage } from "./kit";

const F = PEOPLE.founder;
const see = (state: "visible" | "hidden") => {
  Object.defineProperty(document, "visibilityState", { value: state, configurable: true });
  fireEvent(document, new Event("visibilitychange"));
};
beforeEach(() => {
  cleanDevice();
  localStorage.clear();
  sessionStorage.clear();
  see("visible");
});
const device = deviceOf({ userAgent: "" }, { width: 390, height: 844 });

/** A player as a browser has it: jsdom has the element and nothing that moves in it. */
function player(id: string, seconds = 20) {
  const el = document.createElement("video");
  el.dataset.item = id;
  document.body.append(el);
  return drive(el, seconds);
}
function drive(el: HTMLVideoElement, seconds = 20) {
  let at = 0;
  Object.defineProperty(el, "currentTime", { get: () => at, configurable: true });
  Object.defineProperty(el, "duration", { get: () => seconds, configurable: true });
  const say = (what: string) => el.dispatchEvent(new Event(what)); // like the real ones, they don't come back up
  return {
    el,
    say,
    jump: (to: number) => void (at = to),
    play: () => say("playing"),
    run(to: number, step = 0.25) {
      while (at < to) {
        at = Math.min(to, at + step);
        say("timeupdate");
      }
    },
    end() {
      say("ended");
      at = 0;
    },
  };
}

describe("a visit, followed", () => {
  type Told = { id: string; now: VisitNow; going: boolean };
  let told: Told[];
  let answer: () => Promise<boolean>;
  let stop: () => void;
  const start = () =>
    (stop = follow({
      ...{ code: "x", device },
      send: (id, now, going) => (told.push({ id, now, going }), answer()),
    }));
  const go = (ms: number) => vi.advanceTimersByTimeAsync(ms);
  const last = () => told.at(-1)!;
  const visits = () => new Set(told.map((t) => t.id)).size;
  beforeEach(() => {
    vi.useFakeTimers();
    told = [];
    answer = async () => true;
  });
  afterEach(() => {
    stop();
    document.body.replaceChildren();
    vi.useRealTimers();
  });

  it("is told at once, then now and then while they stay, and once more as they go", async () => {
    start();
    expect(told).toHaveLength(1);
    expect(last()).toMatchObject({ going: false, now: { stay: 0, nth: 1, items: {} } });
    await go(60_000);
    expect(told.length).toBeGreaterThan(3);
    expect(told.length).toBeLessThan(7);
    await go(4_000);
    see("hidden");
    expect(last()).toMatchObject({ going: true, now: { stay: 64 } });
    expect(visits()).toBe(1);
  });

  it("a page in the background isn't being looked at", async () => {
    see("hidden");
    start();
    await go(60_000);
    expect(told).toHaveLength(0); // opened behind another page, and not seen yet
    see("visible");
    await go(10_000);
    see("hidden");
    await go(10 * 60_000);
    see("visible");
    await go(5_000);
    see("hidden");
    expect(last().now.stay).toBe(15);
    expect(visits()).toBe(1);
  });

  it("nobody there for a while stops the clock, a video that plays doesn't", async () => {
    start();
    await go(IDLE + 60_000);
    see("hidden");
    expect(last().now.stay).toBeLessThanOrEqual(IDLE / 1000 + 1);
    see("visible");
    const before = last().now.stay;
    const p = player("a", 600);
    p.play();
    for (let s = 1; s <= 300; s++) {
      p.run(s);
      await go(1000);
    }
    see("hidden");
    expect(last().now.stay - before).toBeGreaterThan(295);
  });

  it("a refresh goes on with the same visit, and coming back later is another one", async () => {
    start();
    const p = player("a");
    p.play();
    p.run(10);
    await go(5_000);
    fireEvent(window, new Event("pagehide"));
    stop();
    start();
    await go(2_000);
    see("hidden");
    expect(visits()).toBe(1);
    expect(last().now).toMatchObject({ stay: 7, nth: 1, items: { a: { n: 1, part: 50 } } });
    await go(GAP + 1000);
    see("visible");
    expect(visits()).toBe(2);
    expect(last().now).toMatchObject({ stay: 0, nth: 2, items: {} });
  });

  it("the link pressed again is another visit, on the same device", async () => {
    start();
    await go(3_000);
    stop();
    sessionStorage.clear(); // a new tab
    start();
    expect(visits()).toBe(2);
    expect(last().now.nth).toBe(2);
  });

  it("a phone that dies loses a few seconds, not the visit", async () => {
    start();
    player("a").play();
    await go(47_000);
    // Nothing more is ever heard of it.
    expect(last().now.stay).toBeGreaterThanOrEqual(30);
    expect(last().now.items.a!.n).toBe(1);
  });

  it("a video: once is once, whatever is paused, and only what was played was watched", async () => {
    start();
    const p = player("a");
    p.play();
    expect(last().now.items.a).toMatchObject({ n: 1 }); // known the moment it starts
    p.run(5);
    p.say("pause");
    p.play();
    p.run(10);
    p.jump(18); // to see how it ends
    p.say("timeupdate");
    p.run(20);
    p.end();
    expect(last().now.items.a).toEqual({ n: 1, sec: 12, part: 60, bad: false });
    p.play();
    p.run(20);
    p.end();
    expect(last().now.items.a).toEqual({ n: 2, sec: 32, part: 100, bad: false });
    // Closed and opened again: another player, another time.
    p.el.remove();
    player("a").play();
    expect(last().now.items.a!.n).toBe(3);
  });

  it("one that doesn't start is said, until it does", async () => {
    start();
    const p = player("a");
    p.say("error");
    expect(last().now.items.a).toEqual({ n: 0, sec: 0, part: 0, bad: true });
    p.play();
    expect(last().now.items.a).toMatchObject({ n: 1, bad: false });
    p.say("error"); // its address ran out in the middle: it did start
    expect(last().now.items.a!.bad).toBe(false);
  });

  it("what is opened is counted, whatever is under the finger", async () => {
    start();
    document.body.insertAdjacentHTML(
      "beforeend",
      `<a data-item="broll"><b>Go</b></a><button>Other</button>`,
    );
    fireEvent.click(document.querySelector("b")!);
    fireEvent(
      document.querySelector("b")!,
      new MouseEvent("auxclick", { bubbles: true, button: 1 }),
    );
    fireEvent(
      document.querySelector("b")!,
      new MouseEvent("auxclick", { bubbles: true, button: 2 }),
    );
    fireEvent.click(document.querySelector("button")!);
    expect(last().now.items).toEqual({ broll: { n: 2, sec: 0, part: 0, bad: false } });
  });

  it("told that it doesn't count, it says no more", async () => {
    answer = async () => false;
    start();
    await go(10);
    player("a").play();
    await go(60_000);
    see("hidden");
    expect(told).toHaveLength(1);
  });

  it("no signal: the next one says it all. A no: nothing more", async () => {
    answer = () => Promise.reject(new Offline());
    start();
    await go(20_000);
    answer = async () => true;
    await go(20_000);
    expect(last().now.stay).toBeGreaterThan(25);
    // A server that stumbles is asked again. One that goes on saying no isn't.
    let noes = 0;
    answer = () => (noes++ ? Promise.resolve(true) : Promise.reject(new Refused("bad_call")));
    await go(60_000);
    expect(noes).toBeGreaterThan(2);
    answer = () => Promise.reject(new Refused("bad_call"));
    await go(3 * 60_000 - 1000);
    const many = told.length;
    fireEvent.keyDown(document.body);
    await go(60_000);
    expect(told).toHaveLength(many);
  });

  it("a database that doesn't count yet is asked once", async () => {
    answer = () => Promise.reject(new Refused("not_ready"));
    start();
    await go(60_000);
    expect(told).toHaveLength(1);
  });

  it("a browser that keeps nothing still counts, and doesn't guess", async () => {
    const shut = vi.spyOn(Storage.prototype, "getItem").mockImplementation(() => {
      throw new Error("closed");
    });
    start();
    expect(last().now.nth).toBe(0);
    shut.mockRestore();
  });
});

it("knows a device by what it says of itself", () => {
  const of = (userAgent: string, maxTouchPoints = 0) => {
    const { kind, system, browser, model } = deviceOf(
      { userAgent, maxTouchPoints },
      { width: 1, height: 1 },
    );
    return [kind, system, browser, model].join("|");
  };
  const APPLE = "AppleWebKit/605.1.15 (KHTML, like Gecko)";
  const CHROME = "AppleWebKit/537.36 (KHTML, like Gecko)";
  const IPHONE = `Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) ${APPLE}`;
  const MAC = `Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) ${APPLE} Version/18.5 Safari/605.1.15`;
  expect(of(`${IPHONE} Version/18.5 Mobile/15E148 Safari/604.1`)).toBe("phone|iOS|Safari|");
  expect(of(`${IPHONE} CriOS/131.0 Mobile/15E148 Safari/604.1`)).toBe("phone|iOS|Chrome|");
  expect(of(`${IPHONE} Mobile/22F76 Instagram 350.0 (iPhone15,2)`)).toBe("phone|iOS|Instagram|");
  expect(of(`${IPHONE} Mobile/22F76`)).toBe("phone|iOS||");
  expect(of(MAC)).toBe("computer|macOS|Safari|");
  expect(of(MAC, 5)).toBe("tablet|iPadOS|Safari|");
  expect(
    of(`Mozilla/5.0 (Linux; Android 10; K) ${CHROME} Chrome/131.0.0.0 Mobile Safari/537.36`),
  ).toBe("phone|Android|Chrome|");
  expect(
    of(
      `Mozilla/5.0 (Linux; Android 14; SM-S911B Build/UP1A) ${CHROME} SamsungBrowser/26.0 Chrome/122.0 Mobile Safari/537.36`,
    ),
  ).toBe("phone|Android|Samsung Internet|SM-S911B");
  expect(
    of(`Mozilla/5.0 (Linux; Android 14; SM-X200) ${CHROME} Chrome/131.0.0.0 Safari/537.36`),
  ).toBe("tablet|Android|Chrome|SM-X200");
  expect(
    of(
      `Mozilla/5.0 (Windows NT 10.0; Win64; x64) ${CHROME} Chrome/131.0.0.0 Safari/537.36 Edg/131.0`,
    ),
  ).toBe("computer|Windows|Edge|");
  expect(of("")).toBe("computer|||");
});

it("says a moment by the clock in Tunis, and a time in a few letters", () => {
  const now = new Date("2026-12-31T12:00:00Z");
  expect(moment("2026-12-31T10:20:00Z", "en", now)).toBe("31 Dec at 11:20");
  expect(moment("2026-12-31T10:20:00Z", "fr", now)).toBe("31 déc. à 11:20");
  expect(moment("2026-12-31T23:30:00Z", "en", now)).toBe("1 Jan 2027 at 00:30"); // already January there
  expect([3, 60, 252, 3900].map(lasting)).toEqual(["3 s", "1 min", "4 min 12 s", "1 h 05 min"]);
});

/** A delivery with two videos, an ad, an invoice and a library. */
const ready = async (s: Stage, lang: "en" | "fr", titles = ["The morning jar", "ريحة الصباح"]) => {
  const id = crypto.randomUUID();
  const code = codeFor("Maison Lumière", 10);
  const by = (door: string, args: object) =>
    s.server.call(F, door, args as Record<string, unknown>);
  const p_data = { name: "Maison Lumière", code, lang, broll: "https://drive.example/broll" };
  await by("next_delivery_save", { p_id: id, p_data });
  const files = [...titles.map((t) => ["video", t]), ["ad", ""], ["invoice", ""]];
  for (const [n, [kind, title]] of files.entries())
    await by("next_delivery_file", {
      p_id: crypto.randomUUID(),
      p_data: {
        ...{ delivery: id, kind, title, file: `${crypto.randomUUID()}/f` },
        ...{ size: 1000, w: 720, h: 1280, seconds: 20, pos: n },
      },
    });
  return { id, path: offerPath(code), desk: `/next/deliveries/${id}` };
};

describe.each(LANGS)("the visits, in %s", (lang) => {
  it("the client watches, and the founder sees all of it", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const { path, desk } = await ready(s, lang);
    let v = visit(s.server, { lang, as: F, path: desk });
    const d = v.w.delivery;
    const f = v.w.final;
    await v.sees(d.notOpened);
    await v.title(d.visits);
    v.close();

    // His own look at their page, from his own app.
    v = visit(s.server, { lang, as: F, path });
    await v.press(f.watch("The morning jar"));
    drive((await v.window("The morning jar")).querySelector("video")!).play();
    await aWhile();
    v.close();
    expect(await s.count("from g.delivery_visits")).toBe(0);
    sessionStorage.clear();

    const c = visit(s.server, { lang, path });
    await c.press(f.watch("The morning jar"));
    const p = drive((await c.window("The morning jar")).querySelector("video")!);
    p.play();
    p.run(20);
    p.end();
    fireEvent.click(screen.getByRole("link", { name: f.brollGo }));
    await waitFor(async () =>
      expect(
        await s.count("from g.delivery_looks where n = 1 and (part = 100 or kind = 'broll')"),
      ).toBe(2),
    );
    // Gone, and back by the same link the day after.
    c.close();
    sessionStorage.clear();
    await waitFor(async () => expect(await s.count("from g.delivery_visits")).toBe(1));
    await s.server.db.query("update g.delivery_visits set at = '2026-12-30T08:00:00Z', stay = 252");
    const again = visit(s.server, { lang, path });
    await again.sees(f.finalsShut);
    await waitFor(async () => expect(await s.count("from g.delivery_visits")).toBe(2));
    again.close();
    await s.server.db.query(
      "update g.delivery_visits set at = '2026-12-31T10:20:00Z', stay = 0 where nth = 2",
    );

    v = visit(s.server, { lang, as: F, path: "/next/deliveries" });
    const at = moment("2026-12-31T10:20:00Z", lang);
    await v.sees(d.opened(2, at));
    await v.sees(d.watched(1, 2));
    v.close();
    v = visit(s.server, { lang, as: F, path: desk });
    await v.sees(d.opened(2, at));
    await v.sees(d.watched(1, 2));
    const [first, second] = await waitFor(() => {
      const heads = [...document.querySelectorAll<HTMLElement>(".dv-v .list > li")];
      expect(heads).toHaveLength(2);
      return heads as [HTMLElement, HTMLElement];
    });
    expect(first).toHaveTextContent(d.nth(2));
    expect(first).toHaveTextContent(d.onlyLooked);
    expect(second).toHaveTextContent(d.stayed("4 min 12 s"));
    expect(second).toHaveTextContent(
      `The morning jar ${d.played(1)}, ${d.part(100)}, ${d.playedFor("20 s")}`,
    );
    expect(second).toHaveTextContent(`${d.broll} ${d.openedIt(1)}`);
    const things = document.querySelector<HTMLElement>(".dv-things")!;
    expect(within(things).getAllByText(d.notYet)).toHaveLength(3); // the second video, the ad, the invoice
  });
});

it("a delivery from before the counting says so", async () => {
  const s = await stage("empty");
  const { desk } = await ready(s, "en");
  await s.server.db.query(
    "update g.deliveries set at = '2026-12-29T10:00:00Z', counted_from = '2026-12-31T10:00:00Z'",
  );
  const v = visit(s.server, { lang: "en", as: F, path: desk });
  await v.sees(v.w.delivery.from(moment("2026-12-31T10:00:00Z", "en")));
  await v.sees(v.w.delivery.notOpened);
});

it("a page whose visits can't be told works all the same", async () => {
  const s = await stage("empty");
  const { path } = await ready(s, "en");
  const c = visit(s.server, {
    ...{ lang: "en", path },
    wire: () => ({ visit: () => Promise.reject(new Refused("not_ready")) }),
  });
  await c.press(c.w.final.watch("The morning jar"));
  const film = await c.window("The morning jar");
  drive(film.querySelector("video")!).play();
  await c.press(c.w.final.after, film);
  await c.window("ريحة الصباح");
});

it("a refresh in the middle, on the real page: one visit, and what is opened after it counts too", async () => {
  const s = await stage("empty");
  const { path } = await ready(s, "en");
  const ad = async (c: ReturnType<typeof visit>) => c.press(c.w.final.adOpen);
  const first = visit(s.server, { lang: "en", path });
  await first.press(first.w.final.watch("The morning jar"));
  const p = drive((await first.window("The morning jar")).querySelector("video")!);
  p.play();
  p.run(4);
  await aWhile(1200);
  fireEvent(window, new Event("pagehide"));
  first.close();
  const second = visit(s.server, { lang: "en", path });
  await second.sees(second.w.final.finalsShut);
  await aWhile(1500);
  await ad(second);
  fireEvent(window, new Event("pagehide"));
  second.close();
  await waitFor(async () =>
    expect(await s.count("from g.delivery_looks where kind = 'ad' and n = 1")).toBe(1),
  );
  expect(await s.count("from g.delivery_visits")).toBe(1);
  expect(await s.count("from g.delivery_looks where kind = 'video' and n = 1")).toBe(1);
});
