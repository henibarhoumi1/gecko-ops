import { screen, waitFor, within } from "@testing-library/react";
import { Offline, type Wire } from "../data/wire";
import { here, plus } from "../day/day";
import { minutes, shares, shotsOf, wrapAt, type Day } from "../shoot/day";
import { LANGS, PEOPLE, aWhile, cleanDevice, stage, visit, type Stage } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});

/** A phone whose signal is ours to cut before the page even opens. */
const phone = (on: boolean) => {
  const at = { on };
  const wire = (real: Wire): Partial<Wire> => ({
    call: (door, args) => (at.on ? real.call(door, args) : Promise.reject<never>(new Offline())),
  });
  return Object.assign(at, { wire });
};
const JAR = "The jar on the table";
const HAND = "Her hand opens it";
const CLAY = "Hands on wet clay";
const CUP = "The last cup";
const STEAM = "Steam over the cup";

/** Three made-up brands with a reel each: four shots. */
async function three(s: Stage) {
  const sable = await s.doing.brand("Atelier Sable", "2027-01");
  const zitoun = await s.doing.brand("Café Zitoun", "2027-01");
  const jar = await s.doing.reel(s.month, [
    ["title", "The jar"],
    ["see", JAR],
    ["say", "Rien d’autre."],
    ["see", HAND],
    ["say", "Juste ça."],
    ["note", "Only the office reads this"],
  ]);
  const bowl = await s.doing.reel(sable.month, [
    ["title", "The bowl"],
    ["see", CLAY],
    ["say", "نفس واحد"],
  ]);
  const cup = await s.doing.reel(zitoun.month, [
    ["title", CUP],
    ["hook", "Nobody orders this one."],
  ]);
  return { jar, bowl, cup, sable, zitoun };
}
/** A planned day of these reels, through the same door the screens use. */
async function planned(s: Stage, reels: string[], day = here(), more: object = {}) {
  const id = crypto.randomUUID();
  const F = PEOPLE.founder;
  await s.doing.press(F, "day", id, { day, at: "09:00", place: "Studio in La Marsa", ...more });
  await s.doing.press(F, "day_reels", id, { reels });
  return id;
}
/** A shot as it stands on the set. */
const shot = async (name: string) => {
  const all = await screen.findAllByText(name);
  return all.map((x) => x.closest<HTMLElement>(".on-shot")).find(Boolean)!;
};

describe.each(LANGS)("a shoot of three brands, in %s", (lang) => {
  it(
    "runs from the plan to the wrap, an hour of it without signal",
    { timeout: 90_000 },
    async () => {
      const s = await stage("empty");
      await three(s);
      const as = (path: string, wire?: (real: Wire) => Partial<Wire>) =>
        visit(s.server, { lang, as: PEOPLE.founder, path, wire });

      // The plan.
      let v = as("/next/shoots");
      const { w } = v;
      const t = w.shoots;
      await v.sees(t.empty);
      await v.press(t.new);
      let win = await v.window(t.new);
      await v.press(t.save, win);
      await v.sees(t.needsDay);
      await v.hand.type(within(win).getByLabelText(new RegExp(`^${t.day}`)), plus(here(), 1));
      await v.hand.type(within(win).getByLabelText(t.from), "09:00");
      await v.hand.type(within(win).getByLabelText(t.until), "18:00");
      await v.hand.type(within(win).getByLabelText(t.place), "Studio in La Marsa");
      await v.press(t.save, win);
      await v.sees(t.noReels);
      await v.hand.click(screen.getAllByRole("button", { name: t.pick })[0]!);
      win = await v.window(t.pick);
      for (const name of [/The jar/, /The bowl/, new RegExp(CUP)])
        await v.hand.click(within(win).getByRole("checkbox", { name }));
      await v.press(t.pickDone(3), win);
      for (const x of [JAR, HAND, CLAY]) await v.sees(x);
      await v.sees(new RegExp(t.shots(4)));

      // Somebody to call, a picture for later, and what the day costs.
      await v.press(t.add.who);
      win = await v.window(t.add.who);
      await v.hand.type(within(win).getByLabelText(t.field.name), "Karim");
      await v.hand.type(within(win).getByLabelText(t.field.phone), "+000 111");
      await v.press(t.save, win);
      await v.sees("Karim");
      await v.press(t.addShot);
      win = await v.window(t.addShot);
      await v.hand.type(within(win).getByLabelText(t.field.shot), STEAM);
      await v.hand.click(within(win).getByRole("checkbox", { name: t.field.nice }));
      await v.press(t.save, win);
      await v.sees(STEAM);
      await v.press(t.addCost);
      win = await v.window(t.addCost);
      await v.hand.type(within(win).getByLabelText(t.field.label), "Studio");
      await v.press(t.save, win);
      await v.sees(t.field.amountBad);
      await v.hand.type(within(win).getByLabelText(new RegExp(`^${t.field.amount}`)), "590");
      await v.press(t.save, win);
      expect((await screen.findAllByText("590 DT")).length).toBe(2);
      await v.press(t.crewMake);
      await v.press(t.sort.place);
      await waitFor(() =>
        expect(screen.getByRole("button", { name: t.sort.place })).toHaveAttribute(
          "aria-pressed",
          "true",
        ),
      );
      await v.press(t.sort.script);
      await v.settled();
      const { rows } = await s.server.db.query<{ id: string; code: string }>(
        "select id, code from g.days",
      );
      const { id, code } = rows[0]!;
      v.close();

      // The set. The signal goes before the first shot.
      const first = phone(true);
      v = as(`/next/shoots/${id}?see=set`, first.wire);
      await v.sees(t.progress(0, 5));
      await aWhile();
      first.on = false;
      const on = async (name: string, button: string) => v.press(button, await shot(name));
      await on(JAR, t.got);
      await v.sees(t.progress(1, 5));
      await on(HAND, t.again);
      await on(HAND, t.got);
      await v.sees(new RegExp(t.tries(2)));
      // Pressed again, it is what it was before, and pressed once more it is got.
      await on(HAND, t.got);
      await v.sees(t.progress(1, 5));
      await within(await shot(HAND)).findByText(new RegExp(t.tries(1)));
      await on(HAND, t.got);
      await v.sees(t.progress(2, 5));
      await on(HAND, t.toEdit);
      win = await v.window(t.toEdit);
      await v.hand.type(within(win).getByRole("textbox"), "The second take is the one");
      await v.press(t.noteAdd, win);
      await v.sees("The second take is the one");
      // One too many goes again.
      await on(HAND, t.toEdit);
      win = await v.window(t.toEdit);
      await v.hand.type(within(win).getByRole("textbox"), "Not this one");
      await v.press(t.noteAdd, win);
      const extra = (await screen.findByText("Not this one")).closest<HTMLElement>(".on-note")!;
      await v.press(t.noteGone, extra);
      await waitFor(() => expect(screen.queryByText("Not this one")).toBeNull());
      // A word changes on set, and the script has it.
      await v.hand.click(within(await shot(CLAY)).getByRole("button", { name: new RegExp(CLAY) }));
      win = await v.window(t.read);
      await v.press(/نفس واحد/, win);
      const words = await within(win).findByRole("textbox", { name: t.line });
      await v.hand.clear(words);
      await v.hand.type(words, "نفس طويل");
      await v.press(t.lineSave, win);
      await within(win).findByText("نفس طويل");
      await v.press(w.done.close, win);
      // What is only nice to have steps aside, and comes back.
      await v.press(t.late);
      await v.sees(t.progress(2, 4));
      await v.press(t.lateOff);
      await v.sees(t.progress(2, 5));
      await aWhile();
      expect(await s.count("from g.day_shots")).toBe(0);
      v.close();

      // The phone was closed. It opens again, still without signal, and nothing is lost.
      const second = phone(false);
      v = as(`/next/shoots/${id}`, second.wire);
      await v.sees(t.progress(2, 5));
      await v.sees("The second take is the one");
      await on(CLAY, t.got);
      await v.sees(t.progress(3, 5));
      await aWhile();
      v.close();

      // The signal is back.
      v = as(`/next/shoots/${id}`);
      await v.sees(t.progress(3, 5));
      await v.settled();
      expect(await s.count("from g.day_shots where state = 'got'")).toBe(3);
      expect(await s.count("from g.day_shots where takes = 2")).toBe(1);
      expect(await s.count("from g.day_notes where not gone")).toBe(1);
      expect(await s.count("from g.lines where text = 'نفس طويل'")).toBe(1);
      expect(await s.count("from g.day_log where what = 'shot'")).toBe(6);

      // The wrap. The cup was never filmed, so it stays behind.
      const sent = () => s.count("from g.reels where step = 'edit'");
      const wrap = async () => {
        await v.press(t.wrapUp);
        const box = await v.window(t.wrapUp);
        expect(within(box).getByRole("checkbox", { name: new RegExp(CUP) })).not.toBeChecked();
        await v.press(t.wrapGo, box);
        await waitFor(async () => expect(await sent()).toBe(2));
      };
      await wrap();
      const said = await screen.findByText(t.wrapped);
      await v.press(w.done.undo, said.closest<HTMLElement>(".note")!);
      await waitFor(async () => expect(await sent()).toBe(0));
      await v.settled();
      await wrap();
      await v.settled();
      expect(await s.count("from g.days where state = 'wrapped'")).toBe(1);
      v.close();

      // The crew opens the link: who and where, no money, no phone, no notes of the office.
      const crew = phone(true);
      const open = () =>
        visit(s.server, { lang, as: null, path: `/call/${code}`, wire: crew.wire });
      v = open();
      await v.sees("Karim");
      await v.sees("Studio in La Marsa");
      await v.sees(JAR);
      for (const x of [/590/, /111/, /Only the office/, /second take/])
        expect(document.body.textContent).not.toMatch(x);
      v.close();
      crew.on = false;
      v = open();
      await v.sees(new RegExp(t.crewOld("X").split("X")[0]!));
      await v.sees("Karim");
      v.close();
      crew.on = true;
      await s.doing.press(PEOPLE.founder, "day_link", id, { code: null });
      v = open();
      await v.sees(t.goneTitle);
      v.close();

      // And whoever cuts the reel reads what was said on set.
      v = visit(s.server, { lang, as: PEOPLE.editor, path: `/next/months/${s.month}` });
      const button = new RegExp(`^(${w.review.add.reel}|${w.review.open.reel}|${w.cut.give})$`);
      await v.hand.click((await screen.findAllByRole("button", { name: button }))[0]!);
      win = await v.window("The jar");
      await within(win).findByText("The second take is the one");
    },
  );

  it("stands on the day and on the calendar", async () => {
    const s = await stage("empty");
    const { jar } = await three(s);
    const id = await planned(s, [jar], plus(here(), 1));
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/" });
    await v.sees(v.w.today.shootIn(1));
    await v.hand.click(screen.getByRole("link", { name: v.w.calendar.title }));
    if (plus(here(), 1).slice(0, 7) !== here().slice(0, 7)) await v.press(v.w.calendar.after);
    // The month of the brand is in the menu too. This is the one on the calendar.
    const there = async () =>
      (await screen.findAllByRole("link", { name: /Maison Lumière/ })).find((a) =>
        a.classList.contains("shoot"),
      );
    await waitFor(async () => expect(await there()).toBeTruthy());
    await v.hand.click((await there())!);
    await waitFor(() => expect(location.pathname).toBe(`/next/shoots/${id}`));
    await v.sees(JAR);
  });
});

it("a day is for the founder and the producer, and its link for whoever has it", async () => {
  const s = await stage("empty");
  const { jar } = await three(s);
  const id = await planned(s, [jar]);
  const ask = (who: string | null) => s.server.call(who, "next_day", { p_day: id });
  await expect(ask(PEOPLE.producer)).resolves.toMatchObject({ id });
  for (const who of [PEOPLE.editor, PEOPLE.client, PEOPLE.stranger, null])
    await expect(ask(who)).rejects.toThrow();
  for (const who of [PEOPLE.editor, PEOPLE.client])
    await expect(s.doing.press(who, "day_drop", id)).rejects.toThrow();
  expect(await s.server.call(null, "crew_day", { p_code: "a".repeat(24) })).toBeNull();
});

it("two phones on one shot: the later press counts, whatever arrives first", async () => {
  const s = await stage("empty");
  const { jar } = await three(s);
  const id = await planned(s, [jar]);
  const { rows } = await s.server.db.query<{ id: string }>(
    "select id from g.lines where text = $1",
    [JAR],
  );
  const press = (who: string, state: string, ago: number) =>
    s.doing.press(who, "shot", id, {
      ...{ shot: rows[0]!.id, state },
      at_time: new Date(Date.now() - ago * 60_000).toISOString(),
    });
  await press(PEOPLE.founder, "again", 5);
  await press(PEOPLE.producer, "got", 20);
  expect(await s.count("from g.day_shots where state = 'again' and takes = 2")).toBe(1);
});

it("the next guess is made of the days that were wrapped", async () => {
  const s = await stage("empty");
  const { jar, bowl } = await three(s);
  const id = await planned(s, [jar], plus(here(), -1));
  const F = PEOPLE.founder;
  const ago = (h: number) => new Date(Date.now() - h * 3_600_000).toISOString();
  await s.doing.press(F, "day_state", id, { state: "on", at_time: ago(5) });
  for (const text of [JAR, HAND]) {
    const { rows } = await s.server.db.query<{ id: string }>(
      "select id from g.lines where text = $1",
      [text],
    );
    await s.doing.press(F, "shot", id, { shot: rows[0]!.id, state: "got", at_time: ago(4) });
  }
  await s.doing.press(F, "day_state", id, { state: "wrapped", filmed: [], at_time: ago(3) });
  const next = await planned(s, [bowl]);
  const day = (await s.server.call(F, "next_day", { p_day: next })) as Day;
  expect(day.past).toEqual({ days: 1, shots: 2, minutes: 120 });
});

describe("the numbers of a day", () => {
  const cost = (amount: number, brand: string | null) => ({
    ...{ id: crypto.randomUUID(), kind: "cost" as const, pos: 0, label: "x" },
    ...{ amount, brand },
  });
  const reel = (brand: string) => ({
    ...{ id: crypto.randomUUID(), brand, kind: "reel" as const, title: "" },
    lines: [],
  });
  const day = {
    brands: ["a", "b", "c"],
    script: [reel("a"), reel("a"), reel("b"), reel("c")],
    things: [cost(100, null), cost(50.5, "b")],
    split: "even" as const,
  };
  it("what is shared is shared to the millime", () => {
    const even = shares(day);
    expect(even.total).toBe(150.5);
    expect(even.by.map((x) => x.amount)).toEqual([33.333, 83.834, 33.333]);
    expect(even.by.reduce((n, x) => n + x.amount, 0)).toBeCloseTo(150.5, 6);
    expect(shares({ ...day, split: "reels" }).by.map((x) => x.amount)).toEqual([50, 75.5, 25]);
    expect(shares({ ...day, brands: [], script: [] })).toEqual({
      total: 150.5,
      by: [{ brand: "b", amount: 50.5 }],
    });
  });
  it("a guess at first, then the pace of the days before, then the pace of today", () => {
    const sheet = { ...day, marks: [], began: null } as unknown as Day;
    const shots = shotsOf(sheet);
    expect(shots).toHaveLength(4);
    expect(minutes({}, shots)).toBe(15 + 8 + 4 * 4);
    const past = { days: 2, shots: 20, minutes: 200 };
    expect(minutes({ past }, shots)).toBe(40);
    // Three shots took an hour where thirty minutes were planned: the last one takes twice as long.
    const now = Date.now();
    const got = shots.slice(0, 3).map((x, i) => ({
      ...{ shot: x.id, state: "got" as const, takes: 1 },
      at: new Date(now - (2 - i) * 60_000).toISOString(),
    }));
    const began = new Date(now - 3_600_000).toISOString();
    const end = wrapAt({ ...sheet, past, began, marks: got }, shots, now);
    expect([end.left, end.from, Math.round((end.at - now) / 60_000)]).toEqual([1, 3, 20]);
  });
});
