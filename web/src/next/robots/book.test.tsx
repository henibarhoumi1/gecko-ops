import { screen, waitFor, within } from "@testing-library/react";
import { here, plus } from "../day/day";
import { takenOn, type BookThing } from "../studio/things";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

// jsdom draws no picture. In a browser the file is made small; here the small one is given.
vi.mock("../base/photo", () => ({
  square: (f: File) =>
    f.type.startsWith("image/")
      ? Promise.resolve("data:image/jpeg;base64,AAAA")
      : Promise.reject(new Error("no")),
  light: (f: File) => Promise.resolve(f),
}));
beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const CAST = [
  ["person", "Lina", { role: "Actress", phone: "+000 222", price: 250, per: "day", note: "Late" }],
  ["place", "Studio Bleu", { address: "Behind the port", price: 400, photo: undefined }],
  ["gear", "Macro lens", { from: "Rental house" }],
] as const;

describe.each(LANGS)("people, places and gear, in %s", (lang) => {
  it(
    "somebody is written down, changed, set aside, and comes back",
    { timeout: 60_000 },
    async () => {
      const s = await stage("empty");
      const v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/book" });
      const { w, hand } = v;
      const b = w.book;
      await v.sees(w.cast.empty.models);
      await v.press(w.cast.add.models);
      let win = await v.window(w.cast.add.models);
      await hand.click(within(win).getByRole("radio", { name: w.cast.gender.woman }));
      await v.press(w.studio.save, win);
      await v.sees(w.studio.bad.needs);
      const field = (label: string) => within(win).getByLabelText(new RegExp(`^${label}`));
      await hand.type(field(b.field.name), "ليلى بن عمر");
      await hand.type(field(b.field.role.person), "Actress");
      await hand.type(field(b.field.phone), "+000 111");
      await hand.type(field(b.field.price), "2x");
      await v.press(w.studio.save, win);
      await v.sees(w.studio.bad.amount);
      await hand.clear(field(b.field.price));
      await hand.type(field(b.field.price), "250,5");
      await hand.selectOptions(field(b.field.per), "day");
      await hand.upload(
        within(win).getByLabelText(b.addPhotos, { selector: "input" }),
        new File(["x"], "a.jpg", { type: "image/jpeg" }),
      );
      await within(win).findByRole("button", { name: w.studio.removeIt("1") });
      await v.press(w.studio.addDays, win);
      await hand.type(within(win).getByLabelText(w.studio.from), plus(here(), 3));
      await v.press(w.studio.outOf5(4), win);
      await v.press(w.studio.save, win);
      await v.sees(w.studio.saved("ليلى بن عمر"));
      await v.sees(new RegExp(b.per.day));
      await v.settled();
      expect(
        await s.count(
          "from g.things where data->>'price' = '250.500' and data->'photos' is not null and data->>'rating' = '4' and data->>'gender' = 'woman' and data->'is' = '[\"model\"]'",
        ),
      ).toBe(1);

      // Taken on that day, free on another.
      await hand.type(screen.getByLabelText(b.freeOn), plus(here(), 3));
      await v.sees(b.taken);
      await hand.clear(screen.getByLabelText(b.freeOn));
      await waitFor(() => expect(screen.queryByText(b.taken)).toBeNull());

      await hand.click(await screen.findByRole("button", { name: /ليلى/ }));
      win = await v.window(b.edit.person);
      await v.press(w.studio.setAside, win);
      const said = await screen.findByText(w.studio.aside("ليلى بن عمر"));
      await v.sees(w.cast.empty.models);
      await v.press(w.done.undo, said.closest<HTMLElement>(".note")!);
      await screen.findByRole("button", { name: /ليلى/ });
      await v.settled();
      expect(await s.count("from g.things where not gone")).toBe(1);
    },
  );

  it(
    "found by who they are, warned about twice, sent to a shoot and to a client",
    { timeout: 60_000 },
    async () => {
      const s = await stage("empty");
      const F = PEOPLE.founder;
      const item = (data: object) => s.doing.press(F, "item", crypto.randomUUID(), data);
      await item({
        ...{ kind: "person", name: "Sana", is: ["model", "ugc"], gender: "woman", age: "25" },
        ...{ price: 300, city: "la marsa", speaks: ["french"], phone: "+000 20 111 222" },
      });
      await item({ kind: "person", name: "Walid", is: ["actor"], gender: "man", price: 150 });
      await item({ kind: "person", name: "Nour", is: ["model"], city: "La Marsa" });
      await item({ kind: "person", name: "Karim", is: ["crew"], craft: ["camera"] });
      await item({ kind: "place", name: "Studio Bleu", type: "studio", has: ["white"] });
      const day = crypto.randomUUID();
      await s.doing.press(F, "day", day, { day: plus(here(), 2), title: "The first one" });
      const v = visit(s.server, { lang, as: F, path: "/next/book/models" });
      const { w, hand } = v;
      const c = w.cast;
      const names = () =>
        ["Sana", "Walid", "Nour", "Karim", "Studio Bleu"].filter((n) =>
          screen.queryByRole("button", { name: new RegExp(`^(. )?${n}`) }),
        );
      await v.sees(c.found(3));
      expect(names()).toEqual(["Sana", "Walid", "Nour"]);
      const of = (label: string) => screen.getByLabelText(label);
      await hand.selectOptions(of(c.facet.gender), "woman");
      expect(names()).toEqual(["Sana"]);
      await v.press(c.clear);
      await v.press(c.more);
      await hand.type(of(c.most), "200");
      expect(names()).toEqual(["Walid"]);
      await v.press(c.clear);
      // One city, however it was written.
      await hand.selectOptions(of(c.facet.city), "la marsa");
      expect(names()).toEqual(["Sana", "Nour"]);
      // Who is missing something, and one press puts it right.
      await v.press(c.todo(3));
      await v.press(
        c.gender.woman,
        screen.getByRole("group", { name: `${c.facet.gender}, Nour` }),
      );
      await v.settled();
      expect(await s.count("from g.things where data->>'gender' = 'woman'")).toBe(2);
      await v.press(c.clear);
      // Somebody on another page.
      await hand.type(of(w.studio.search), "kar");
      expect(await screen.findByRole("link", { name: "Karim" })).toHaveAttribute(
        "href",
        expect.stringContaining("/book/crew?id="),
      );
      await v.press(c.clear);

      // The same number, written another way: she is here already.
      await v.press(c.add.models);
      let win = await v.window(c.add.models);
      await hand.type(within(win).getByLabelText(new RegExp(`^${w.book.field.phone}`)), "20111222");
      expect(within(win).getByRole("status")).toHaveTextContent(c.twin("Sana"));
      await v.press(c.twinOpen, win);
      win = await v.window(w.book.edit.person);
      await hand.selectOptions(within(win).getByLabelText(c.toShoot), day);
      await v.settled();
      expect(await s.count("from g.day_things where data->>'name' = 'Sana'")).toBe(1);
      await hand.selectOptions(within(win).getByLabelText(c.toClient), s.month);
      await v.settled();
      expect(await s.count("from g.things where kind = 'ask' and not gone")).toBe(1);
    },
  );

  it(
    "a client says yes to a face, and never reads a price or a phone",
    { timeout: 60_000 },
    async () => {
      const s = await stage("empty");
      const F = PEOPLE.founder;
      for (const [kind, name, more] of CAST)
        await s.doing.press(F, "item", crypto.randomUUID(), { kind, name, ...more });
      let v = visit(s.server, { lang, as: F, path: `/next/months/${s.month}` });
      const { w, hand } = v;
      const b = w.book;
      await v.press(b.ask);
      const win = await v.window(b.ask);
      await waitFor(() => expect(within(win).getAllByRole("option").length).toBe(3));
      await hand.selectOptions(within(win).getByLabelText(b.askWho), "Lina");
      await hand.type(within(win).getByLabelText(b.askWords), "The voice of the morning");
      await v.press(b.askGo, win);
      await v.sees(b.waits);
      await v.settled();
      v.close();

      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.sees("Lina");
      await v.sees("The voice of the morning");
      expect(document.body.textContent).not.toMatch(/222|250|Late/);
      await v.press(b.clientNo);
      await v.hand.type(screen.getByLabelText(b.clientWhy), "Somebody older");
      await v.press(b.clientSend);
      await v.sees(b.clientSaidNo);
      await v.settled();
      await v.press(b.clientChange);
      await v.press(b.clientYes);
      await v.sees(b.clientSaidYes);
      await v.settled();
      v.close();

      v = visit(s.server, { lang, as: F, path: "/next/" });
      await v.sees(b.todayYes("Yasmine", "Lina"));
    },
  );

  it("from the book onto a shoot, with their price", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const F = PEOPLE.founder;
    for (const [kind, name, more] of CAST)
      await s.doing.press(F, "item", crypto.randomUUID(), { kind, name, ...more });
    const day = crypto.randomUUID();
    await s.doing.press(F, "day", day, { day: plus(here(), 1) });
    const v = visit(s.server, { lang, as: F, path: `/next/shoots/${day}` });
    const { w, hand } = v;
    const t = w.shoots;
    await v.press(t.add.who);
    let win = await v.window(t.add.who);
    const from = await within(win).findByLabelText(w.book.pickFrom);
    await waitFor(() => expect(within(from).getAllByRole("option").length).toBe(2));
    await hand.selectOptions(from, "Lina, Actress");
    expect(within(win).getByLabelText<HTMLInputElement>(t.field.phone).value).toBe("+000 222");
    await v.press(t.save, win);
    expect((await screen.findAllByText("250 DT")).length).toBeGreaterThan(0);
    await v.press(t.edit);
    win = await v.window(t.facts);
    await hand.type(within(win).getByLabelText(t.place), "Studio Bleu");
    expect(within(win).getByLabelText<HTMLInputElement>(t.address).value).toBe("Behind the port");
    await v.press(t.save, win);
    await v.settled();
    const { rows } = await s.server.db.query<{ x: { shoots: { who: string }[] } }>(
      "select set_config('request.jwt.claim.sub', $1, false), public.next_list('book') x",
      [F],
    );
    expect(rows[0]!.x.shoots).toHaveLength(2);
  });

  it("an @ in the words puts somebody on the shot", async () => {
    const s = await stage("empty");
    const F = PEOPLE.founder;
    for (const [kind, name, more] of CAST)
      await s.doing.press(F, "item", crypto.randomUUID(), { kind, name, ...more });
    await s.doing.reel(s.month, [
      ["title", "The jar"],
      ["see", "The table"],
      ["say", "Rien."],
    ]);
    const v = visit(s.server, { lang, as: F, path: `/next/months/${s.month}` });
    const { w, hand } = v;
    await v.reel("The jar");
    await v.cursor("The table");
    await v.write(" ");
    await v.write("{@}");
    const box = await screen.findByRole("dialog", { name: w.book.pickFrom });
    await hand.type(within(box).getByRole("textbox"), "lin{Enter}");
    await waitFor(async () => expect(await v.page()).toContain("see: The table Lina"));
    await v.settled();
    expect(await s.count("from g.lines where about->'who' = '[\"Lina\"]'")).toBe(1);
  });
});

it("an editor has no book", async () => {
  const s = await stage("empty");
  const v = visit(s.server, { lang: "en", as: PEOPLE.editor, path: "/next/book" });
  await waitFor(() => expect(location.pathname).toBe("/next/"));
  expect(screen.queryByText(v.w.cast.menu)).toBeNull();
  await expect(s.server.call(PEOPLE.editor, "next_list", { p_what: "book" })).rejects.toThrow();
});
it("a day is taken by what was written down, or by a shoot", () => {
  const x = { id: "a", busy: [{ from: "2027-01-03", to: "2027-01-05", why: "Away" }] };
  const book = { shoots: [{ who: "a", day: "2027-01-10", shoot: "s" }] };
  const on = (day: string) => takenOn(book, x as unknown as BookThing, day);
  expect(on("2027-01-05")?.why).toBe("Away");
  expect([!!on("2027-01-10"), on("2027-01-06")]).toEqual([true, null]);
});
