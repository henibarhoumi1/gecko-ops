import { screen, waitFor, within } from "@testing-library/react";
import { here, plus } from "../day/day";
import { dinars } from "../offer/address";
import { laterOf, movesOf, toCome, type Money } from "../studio/money";
import { monthName } from "../words";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const F = PEOPLE.founder;
const like = (text: string) =>
  new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s/g, "\\s"));

describe.each(LANGS)("the space of a client, in %s", (lang) => {
  it("has a room for each part of the work", { timeout: 90_000 }, async () => {
    const s = await stage("full");
    const day = crypto.randomUUID();
    await s.doing.press(F, "day", day, { title: "One morning", day: plus(here(), 5), at: "08:30" });
    await s.doing.press(F, "day_reels", day, { reels: [s.reels.agreed] });
    await s.doing.press(F, "month_price", s.month, { price: 3000, deposit: 1500 });
    const v = visit(s.server, { lang, as: F, path: "/next/" });
    const { w, hand } = v;
    const p = w.space;
    const menu = await screen.findByRole("navigation", { name: w.nav.pages });
    await hand.click(await within(menu).findByRole("link", { name: "Maison Lumière" }));
    await v.title("Maison Lumière");
    const room = async (name: string) =>
      hand.click(
        within(await screen.findByRole("navigation", { name: p.rooms })).getByRole("link", {
          name,
        }),
      );

    // The overview: where it stands, what comes next, and the portal as they see it.
    await v.title(p.stands);
    await v.title(p.portal);
    expect(await screen.findByRole("link", { name: w.look.openFor("Yasmine") })).toHaveAttribute(
      "href",
      expect.stringContaining(`/next/as/${s.person}/months/${s.month}`),
    );
    expect(
      screen.getByRole("link", { name: new RegExp(`^${like(p.due(dinars(3000, lang))).source}$`) }),
    ).toBeInTheDocument();
    expect(screen.getByRole("link", { name: new RegExp(p.next("").trim()) })).toHaveAttribute(
      "href",
      `/next/shoots/${day}`,
    );

    await room(p.part.creative);
    await v.title(p.ideas);
    await v.title(p.voice);
    await room(p.part.pre);
    await v.title(p.plan);
    await v.title(w.shoot.title);
    expect(await screen.findByRole("link", { name: /One morning/ })).toBeInTheDocument();
    await room(p.part.production);
    await v.title(p.days);
    expect(await screen.findByRole("link", { name: /One morning/ })).toBeInTheDocument();
    await room(p.part.post);
    await v.title(p.videos);
    await hand.click(await screen.findByRole("button", { name: /نصف وجه/ }));
    const film = await v.window("نصف وجه، ١٤ يوم");
    await hand.click(within(film).getByRole("button", { name: w.done.close }));
    await room(p.part.finance);
    await v.title(p.money);
    expect(await screen.findByText(p.dueAll)).toBeInTheDocument();
    await room(p.part.documents);
    await v.title(w.brands.offers);
    await v.title(w.shelf.papers);
    // The address of a room opens that room.
    expect(location.pathname).toBe(`/next/brands/${s.brand}/documents`);
  });

  it("takes a new client from the page of clients", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.producer, path: "/next/brands" });
    const { w } = v;
    await v.press(w.brands.add);
    const box = await v.window(w.brands.add);
    // It starts on a new name, not on a client you already have.
    await v.hand.type(within(box).getByLabelText(new RegExp(w.newMonth.brandName)), "Atelier Noor");
    await v.press(w.newMonth.go, box);
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/months\//));
    await v.settled();
    const menu = await screen.findByRole("navigation", { name: w.nav.pages });
    await v.hand.click(await within(menu).findByRole("link", { name: "Atelier Noor" }));
    await v.title("Atelier Noor");

    // From their space, a second project starts on them.
    await v.press(w.months.new, screen.getByRole("main"));
    const next = await v.window(w.newMonth.title);
    expect(within(next).getByRole("radio", { name: "Atelier Noor" })).toBeChecked();
    await v.press(w.newMonth.go, next);
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/months\//));
    await v.settled();
    expect(v.store.home()!.months.filter((m) => m.brand !== s.brand)).toHaveLength(2);
  });

  it(
    "goes from one project to another, and a project can have its own name",
    { timeout: 60_000 },
    async () => {
      const s = await stage("full");
      const v = visit(s.server, { lang, as: PEOPLE.producer });
      const { w, hand } = v;
      await v.title(w.months.title);
      await v.press(w.months.new, screen.getByRole("main"));
      const win = await v.window(w.newMonth.title);
      await hand.type(within(win).getByLabelText(w.newMonth.called), "Ramadan launch");
      await v.press(w.newMonth.go, win);
      await v.title(w.month.emptyTitle("Ramadan launch"));
      await v.settled();
      expect(await s.count("from g.months where name = 'Ramadan launch'")).toBe(1);
      v.close();
      const again = visit(s.server, {
        lang,
        as: PEOPLE.producer,
        path: `/next/brands/${s.brand}/creative`,
      });
      const which = await screen.findByLabelText<HTMLSelectElement>(w.space.which);
      await again.sees(w.months.nothing);
      await hand.selectOptions(which, monthName("2027-01", lang));
      await again.title(w.space.ideas);
      await waitFor(() => expect(screen.queryByText(w.months.nothing)).toBeNull());
      expect(screen.getByRole("link", { name: w.space.open })).toHaveAttribute(
        "href",
        `/next/months/${s.month}`,
      );
    },
  );

  it("isn't there for an editor", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.editor, path: `/next/brands/${s.brand}/finance` });
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/?$/));
    expect(screen.queryByRole("heading", { name: v.w.space.menu })).toBeNull();
    expect(document.body.textContent).not.toContain("DT");
  });
});

it("every screen that says what is to come says the same number", () => {
  const pay = (id: string, now: boolean, paid: string | null, brand = "a") => ({
    ...{ id, month: "m", brand, name: "2027-01", made: "2027-01-01T10:00:00Z" },
    ...{ label: now ? "deposit" : "balance", amount: 500, now, paid },
  });
  const m = {
    ...{ what: "money", today: "2027-01-20", next: { invoice: "", quote: "" }, shoots: [] },
    payments: [pay("1", true, "2027-01-05"), pay("2", false, null), pay("3", true, null, "b")],
    items: [
      {
        id: "l",
        kind: "line",
        dir: "in",
        label: "Photos",
        amount: 40,
        brand: "a",
        day: "2027-01-10",
      },
    ],
  } as unknown as Money;
  expect(movesOf(m).filter((x) => !x.paid)).toHaveLength(2);
  expect(laterOf(m)).toBe(500);
  expect(toCome(m)).toBe(1040);
  expect(toCome(m, "a")).toBe(540);
});
