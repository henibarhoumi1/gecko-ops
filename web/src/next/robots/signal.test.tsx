import { screen, waitFor, within } from "@testing-library/react";
import { Offline } from "../data/wire";
import { monthName, nextMonths } from "../words";
import { LANGS, PEOPLE, aWhile, cleanDevice, stage, visit, type Stage } from "./kit";

beforeEach(cleanDevice);
const later = nextMonths(6)[4]!;

async function newMonth(v: ReturnType<typeof visit>, lang: (typeof LANGS)[number]) {
  await v.press(v.w.months.new, await screen.findByRole("main"));
  const box = await v.window(v.w.newMonth.title);
  await v.hand.click(within(box).getByRole("radio", { name: monthName(later, lang) }));
  await v.press(v.w.newMonth.go, box);
  await v.title(v.w.month.emptyTitle(monthName(later, lang, true)));
}
const made = (s: Stage) => s.count("from g.months where name = $1 and not gone", [later]);

describe.each(LANGS)("with and without signal, in %s", (lang) => {
  it("a press without signal shows at once, waits, and goes once", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.title(v.w.months.title);
    await v.sees(v.w.saved.saved);
    v.device.signal(false);
    await newMonth(v, lang);
    await v.sees(v.w.saved.waiting(1));
    expect(await made(s)).toBe(0);
    expect(screen.queryByText(v.w.month.nobody)).toBeNull(); // Yasmine can, and this device doesn't know it yet
    v.device.signal(true);
    await v.sees(v.w.saved.saved);
    await v.sees("Yasmine");
    expect(await made(s)).toBe(1);
  });

  it("answers that get lost: it asks again, and it counts once", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.title(v.w.months.title);
    await v.sees(v.w.saved.saved);
    v.device.lose(3);
    await newMonth(v, lang);
    await v.settled();
    const sent = v.device.calls.filter((c) => c.door === "next_press");
    expect(sent.length).toBeGreaterThan(1);
    expect(new Set(sent.map((c) => c.args.p_id)).size).toBe(1);
    expect(await made(s)).toBe(1);
    expect(
      await s.count("from g.events where what = 'month' and data->>'name' = $1", [later]),
    ).toBe(1);
  });

  it("the tab closed too early: the next visit sends it", async () => {
    const s = await stage("empty");
    let v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.title(v.w.months.title);
    v.device.signal(false);
    await newMonth(v, lang);
    await v.sees(v.w.saved.waiting(1));
    v.close();
    expect(await made(s)).toBe(0);
    v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.title(v.w.months.title);
    await waitFor(async () => expect(await made(s)).toBe(1));
  });

  it("what one person did never goes out under another name", async () => {
    const s = await stage("empty");
    let v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.title(v.w.months.title);
    v.device.signal(false);
    await newMonth(v, lang);
    v.close();
    v = visit(s.server, { lang, as: PEOPLE.producer });
    await v.title(v.w.months.title);
    await aWhile();
    expect(await made(s)).toBe(0);
    v.close();
    v = visit(s.server, { lang, as: PEOPLE.founder });
    await waitFor(async () => expect(await made(s)).toBe(1));
    expect(
      await s.count(
        "from g.events e join g.people p on p.id = e.person_id where e.what = 'month' and e.data->>'name' = $1 and p.name = 'Heni'",
        [later],
      ),
    ).toBe(1);
  });

  it("without signal, the last copy is there, and says how old it is", async () => {
    const s = await stage("full");
    const at = { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` };
    let v = visit(s.server, at);
    await v.reel("Three minutes");
    await aWhile();
    v.close();
    v = visit(s.server, {
      ...at,
      wire: () => ({ call: async () => Promise.reject(new Offline()) }),
    });
    await v.reel("Three minutes");
    await v.sees(new RegExp(v.w.states.lastSeen("X").split("X")[0]!));
    await v.sees(v.w.saved.offline);
  });
});

describe("the live line", () => {
  const lang = "en";
  it("what a colleague does appears by itself", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    await v.title(v.w.month.emptyTitle(monthName("2027-01", lang, true)));
    const reel = await s.doing.reel(s.month, [["title", "Made on another computer"]]);
    await v.reel("Made on another computer");
    await s.doing.press(PEOPLE.producer, "month", crypto.randomUUID(), {
      brand: s.brand,
      name: later,
    });
    const name = new RegExp(`^Maison Lumière\\s*, ${monthName(later, lang, true)}$`);
    expect(await screen.findByRole("link", { name })).toBeInTheDocument();
    expect(reel).toBeTruthy();
  });

  it("the client's page changes when something is given, and hears nothing before", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.client });
    await v.sees(v.w.client.empty);
    await aWhile();
    const calls = v.device.calls.length;
    const reel = await s.doing.reel(s.month, [
      ["title", "Three minutes"],
      ["idea", "One take."],
      ["say", "Quatre."],
    ]);
    await aWhile();
    expect(v.device.calls.length).toBe(calls);
    await s.doing.send(reel);
    await v.title(v.w.client.waitingTitle(1));
    await v.sees("Three minutes");
  });

  it("back after a silence, it catches up", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    await v.title(v.w.month.emptyTitle(monthName("2027-01", lang, true)));
    v.device.signal(false);
    await s.doing.reel(s.month, [["title", "While you were away"]]);
    await aWhile();
    expect(screen.queryByText("While you were away")).toBeNull();
    v.device.signal(true);
    await v.reel("While you were away");
  });

  it("nobody listens to a brand that isn't theirs, or to Gecko's side of their own", async () => {
    const s = await stage("empty");
    const other = await s.doing.brand("Another brand", "2027-01");
    const hears = (who: string, brand: string, side: string) =>
      s.server.hears(who, `g:${brand}:${side}`);
    expect(await hears(PEOPLE.client, s.brand, "client")).toBe(true);
    expect(await hears(PEOPLE.client, s.brand, "gecko")).toBe(false);
    expect(await hears(PEOPLE.client, other.brand, "client")).toBe(false);
    expect(await hears(PEOPLE.editor, other.brand, "gecko")).toBe(false);
    expect(await hears(PEOPLE.stranger, s.brand, "client")).toBe(false);
    expect(await hears(PEOPLE.founder, other.brand, "gecko")).toBe(true);
  });
});
