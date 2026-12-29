import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { readNumbers, toCount, winner, type Results } from "../studio/results";
import { cuesOf, premiere, srt } from "../write/takeout";
import type { PageLine } from "../write/page";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const F = PEOPLE.founder;

describe("numbers", () => {
  it("are found in what somebody copied, in three languages", () => {
    expect(readNumbers("Views 12,345\nLikes 321\nSaves 44")).toEqual({
      ...{ views: 12345, likes: 321, saves: 44 },
    });
    expect(readNumbers("12,3 k vues\n321 J’aime\nDurée 0:07\n35 %")).toEqual({
      ...{ views: 12300, likes: 321 },
    });
    expect(readNumbers("مشاهدات 1200")).toEqual({ views: 1200 });
    expect(readNumbers("nothing 12 here")).toEqual({});
  });
  it("say which start won, and which reels wait to be counted", () => {
    const of = (at: "7" | "30", hook: "a" | "b", views: number) => ({
      ...{ id: at + hook, kind: "result", reel: "r", at, hook, views },
    });
    const all = [of("30", "a", 800), of("30", "b", 1200)];
    expect(winner(all, "r")).toMatchObject({ hook: "b", a: 800, b: 1200 });
    expect(winner(all.slice(0, 1), "r")).toBeNull();
    const list = (day: string) => ({ today: "2027-02-10", items: [], reels: [{ id: "r", day }] });
    const wait = (day: string) => toCount(list(day) as unknown as Results).map((x) => x.at);
    expect(["2027-02-09", "2027-02-03", "2027-01-02"].map(wait)).toEqual([[], ["7"], ["30"]]);
  });
});
it("subtitles follow the script, and the timeline has a marker for each shot", () => {
  const line = (id: string, kind: string, text: string, about = {}) =>
    ({ id, kind, text, about }) as PageLine;
  const page = [
    line("t", "title", "The jar"),
    line("h", "hook", "Nobody opens it like this."),
    line("a", "see", "The jar", { sec: 3 }),
    line("b", "see", "Two <fingers>", { sec: 4 }),
    line("c", "say", "Once a day, never more."),
  ];
  const file = srt(cuesOf(page));
  expect(file).toContain("1\n00:00:00,000 --> 00:00:02,000\nNobody opens it like this.\n");
  expect(file).toContain("2\n00:00:03,000 --> ");
  const xml = premiere([{ name: "The jar", page }]);
  expect(xml.match(/<marker>/g)).toHaveLength(2);
  expect(xml).toContain("Two &#60;fingers&#62;");
  expect(new DOMParser().parseFromString(xml, "text/xml").querySelector("parsererror")).toBeNull();
});

describe.each(LANGS)("what it did, in %s", (lang) => {
  it(
    "numbers, a report, and the client reads it once it is given",
    { timeout: 60_000 },
    async () => {
      const s = await stage("full");
      await s.server.db.query(
        "update g.reels set step = 'live', stand = 'making', since = now() - interval '31 days' where id = $1",
        [s.reels.agreed],
      );
      let v = visit(s.server, { lang, as: PEOPLE.client });
      const { w } = v;
      const r = w.results;
      await v.title(w.client.waitingTitle(2));
      expect(screen.queryByRole("link", { name: w.yours.results })).toBeNull();
      v.close();

      v = visit(s.server, { lang, as: F, path: "/next/results" });
      await v.press(r.writeOf("Three minutes"));
      const win = await v.window(r.of);
      fireEvent.change(within(win).getByLabelText(new RegExp(`^${r.paste}`)), {
        target: { value: "Views 12,345 Likes 321" },
      });
      await within(win).findByText(r.pasted(2));
      expect(within(win).getByLabelText(r.metric.views)).toHaveValue("12345");
      await v.press(w.studio.save, win);
      await v.sees(r.countNone);
      await v.settled();
      await v.hand.click(await screen.findByRole("link", { name: new RegExp(`^${r.report},`) }));
      await v.press(r.say);
      const say = await v.window(r.say);
      await v.hand.type(within(say).getByLabelText(r.words), "A calm month.");
      await v.press(w.studio.save, say);
      await v.press(r.give);
      await v.sees(w.studio.reportGiven());
      await v.settled();
      v.close();

      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.hand.click(await screen.findByRole("link", { name: w.yours.results }));
      const page = await screen.findByRole("article", { name: r.sheet.title });
      expect(page.textContent).toMatch(/12.345/);
      expect(page.textContent).toContain("A calm month.");
      expect(page.textContent).toContain(r.sheet.reels(1, 1));
    },
  );

  it("a client has a page for each thing", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    await s.doing.press(F, "item", s.brand, {
      ...{ kind: "brand", brand: s.brand, voice: "Warm, never loud", note: "Pays late" },
    });
    const v = visit(s.server, { lang, as: PEOPLE.client });
    const y = v.w.yours;
    await v.hand.click(await screen.findByRole("link", { name: y.brand }));
    await v.sees("Warm, never loud");
    await v.title(y.with);
    expect(document.body.textContent).not.toContain("Pays late");
    await v.hand.click(screen.getByRole("link", { name: y.shoot }));
    await v.sees("Maison Lumière, La Marsa");
    await v.sees("Eleven old jars, empty");
    await v.hand.click(screen.getByRole("link", { name: y.home }));
    await v.title(v.w.client.waitingTitle(2));
  });

  it("found and replaced, kept as a format, printed", { timeout: 90_000 }, async () => {
    const s = await stage("empty");
    await s.doing.reel(s.month, [
      ["title", "The jar"],
      ["hook", "Nobody opens the jar like this."],
      ["see", "The Jar on a table"],
      ["say", "Une fois par jour."],
    ]);
    const at = `/next/months/${s.month}`;
    const v = visit(s.server, { lang, as: F, path: at });
    const { w, hand } = v;
    const t = w.take;
    await v.reel("The jar");
    await v.press(t.find);
    await hand.type(screen.getByLabelText(t.find, { selector: "input" }), "jar");
    await v.sees(t.nth(1, 3));
    await hand.type(screen.getByLabelText(t.by), "pot");
    await v.press(t.one);
    await v.sees(t.nth(1, 2));
    await v.press(t.all);
    await v.sees(t.nowhere);
    expect(await v.page()).toEqual([
      ...["title: The pot", "hook: Nobody opens the pot like this."],
      ...["see: The pot on a table", "say: Une fois par jour."],
    ]);
    await v.settled();
    await v.press(t.close);

    const reel = await v.reel("The pot");
    await v.press(w.write.more, reel);
    await hand.click(within(reel).getByRole("menuitem", { name: new RegExp(`^${t.format}`) }));
    const win = await v.window(t.formatWin);
    const name = within(win).getByLabelText(t.formatName);
    await hand.clear(name);
    await hand.type(name, "Slowly");
    await v.press(w.studio.save, win);
    await v.settled();
    expect(
      await s.count(
        "from g.things where kind = 'format' and jsonb_array_length(data->'lines') = 3 and data::text !~ 'par jour'",
      ),
    ).toBe(1);
    await v.press(w.months.add);
    const box = await v.window(w.write.start);
    await hand.click(await within(box).findByRole("button", { name: /^Slowly/ }));
    await v.press(w.write.use, box);
    await v.write("Again");
    expect((await v.page()).slice(4)).toEqual(["title: Again", "hook: ", "see: ", "say: "]);
    await v.settled();
    v.close();

    const p = visit(s.server, { lang, as: F, path: `${at}/scripts` });
    expect(await screen.findByRole("article", { name: "The pot" })).toHaveTextContent(
      "Une fois par jour.",
    );
    p.close();
  });

  it("a box finds everything, and only what somebody may open", async () => {
    const s = await stage("full");
    let v = visit(s.server, { lang, as: F, path: "/next/" });
    await v.title(new RegExp(v.w.today.now));
    fireEvent.keyDown(document, { key: "k", metaKey: true });
    const box = await screen.findByRole("combobox", { name: v.w.box.open });
    await v.hand.type(box, "three min");
    await screen.findByRole("option", { name: /Three minutes/ });
    await v.hand.type(box, "{Enter}");
    await waitFor(() => expect(location.pathname).toBe(`/next/months/${s.month}`));
    v.close();
    v = visit(s.server, { lang, as: PEOPLE.editor, path: "/next/" });
    await v.press(new RegExp(v.w.box.open));
    await v.hand.type(await screen.findByRole("combobox"), v.w.finance.title);
    await v.sees(v.w.box.none);
  });
});
