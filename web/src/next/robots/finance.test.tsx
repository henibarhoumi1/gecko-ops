import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { here } from "../day/day";
import { csv, leaves, monthOf, movesOf, totalOf, type Money } from "../studio/money";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";
import { dinars } from "../offer/address";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const F = PEOPLE.founder;
const id = () => crypto.randomUUID();
/** The spaces inside an amount aren't the ones on a keyboard. */
const like = (text: string) =>
  new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s/g, "\\s"));

describe.each(LANGS)("finance, in %s", (lang) => {
  it(
    "a cost is written down with its receipt, paid, and taken back",
    { timeout: 60_000 },
    async () => {
      const s = await stage("empty");
      const v = visit(s.server, { lang, as: F, path: "/next/finance" });
      const { w, hand } = v;
      const f = w.finance;
      await v.sees(f.empty);
      await v.press(f.add);
      const win = await v.window(f.line.out);
      const field = (label: string) => within(win).getByLabelText(new RegExp(`^${label}`));
      await hand.type(field(f.field.label), "Taxi");
      await v.press(w.studio.save, win);
      await v.sees(w.studio.bad.needs);
      await hand.type(field(f.field.amount), "12,5");
      await hand.clear(field(f.field.paid));
      await hand.upload(
        within(win).getByLabelText(f.addReceipt, { selector: "input" }),
        new File(["%PDF"], "taxi.pdf", { type: "application/pdf" }),
      );
      await within(win).findByRole("button", { name: f.seeReceipt });
      await v.press(w.studio.save, win);
      await v.sees(w.studio.saved("Taxi"));
      await screen.findByRole("heading", { name: f.toPay });
      await v.press(f.itsPaid);
      await v.sees(f.toPayNone);
      await v.settled();
      const paid = "from g.things where kind = 'line' and data ? 'receipt' and data ? 'paid'";
      expect(await s.count(paid)).toBe(1);
      const notes = await screen.findAllByRole("button", { name: w.done.undo });
      await hand.click(notes.at(-1)!);
      await v.press(f.itsPaid);
      await v.settled();
      expect(await s.count(paid)).toBe(1);
    },
  );

  it(
    "a quote is written from the prices, numbered, accepted, and becomes an invoice its client reads",
    { timeout: 90_000 },
    async () => {
      const s = await stage("empty");
      const print = vi.fn();
      vi.stubGlobal("print", print);
      const v = visit(s.server, { lang, as: F, path: "/next/finance?see=papers" });
      const { w, hand } = v;
      const f = w.finance;
      await v.sees(f.papersEmpty);
      await v.press(f.new.quote);
      const win = await v.window(f.new.quote);
      await hand.type(within(win).getByLabelText(f.to), "مقهى الزيتونة");
      await hand.click(within(win).getByRole("radio", { name: f.langs[lang] }));
      await hand.click(
        within(win).getByRole("radio", { name: lang === "fr" ? "Présence" : "Presence" }),
      );
      await v.press(f.new.quote, win);
      await waitFor(() => expect(location.pathname).toMatch(/^\/next\/finance\/./));
      const sheet = () => screen.getByRole("article");
      await screen.findByRole("article");
      expect(sheet()).toHaveTextContent(like(dinars(2999, lang)));
      // Another line, and what it costs: the paper changes, and the costs stay off it.
      await v.press(f.addLine);
      const names = () => screen.getAllByLabelText(f.lineName);
      await hand.type(names().at(-1)!, "Photos");
      await hand.type(screen.getAllByLabelText(f.unit).at(-1)!, "100,5");
      expect(sheet()).toHaveTextContent(like(dinars(3099.5, lang).replace(/,?\.?5 DT/, "")));
      await hand.selectOptions(screen.getByLabelText(f.rates), screen.getByText(/^Assistant/));
      await v.sees(like(f.leaves(dinars(2979.5, lang))));
      expect(sheet()).not.toHaveTextContent("Assistant");
      await v.press(f.number);
      await v.sees(f.numbered(`GK-D-${here().slice(0, 4)}-001`));
      expect(screen.queryByLabelText(f.lineName)).toBeNull();
      await v.press(f.print);
      expect(print).toHaveBeenCalled();
      await v.press(f.saidYes);
      await v.press(like(f.half(dinars(1549.75, lang))));
      await v.sees(new RegExp(f.numberLead("GK-").split("GK-")[0]!));
      await v.press(f.number);
      await v.sees(f.numbered(`GK-${here().slice(0, 4)}-001`));
      await v.settled();
      expect(
        await s.count("from g.things where kind = 'doc' and data->>'number' is not null"),
      ).toBe(2);
    },
  );

  it("a month has a price, an invoice, and what it leaves", { timeout: 90_000 }, async () => {
    const s = await stage("empty");
    const g = visit(s.server, { lang, as: F, path: `/next/months/${s.month}` });
    const { w, hand } = g;
    const f = w.finance;
    await g.press(f.price);
    const win = await g.window(f.priceOf);
    await hand.type(within(win).getByLabelText(f.price), "2999");
    expect(within(win).getByLabelText(f.first)).toHaveValue("1500");
    await g.press(w.studio.save, win);
    await g.settled();
    await screen.findByText(like(`${w.money.label.balance}, ${dinars(1499, lang)}`));
    await s.doing.press(F, "item", id(), {
      ...{ kind: "line", dir: "out", label: "Editor", amount: 200, month: s.month, day: here() },
    });
    await g.sees(like(dinars(2799, lang)));
    await hand.click((await screen.findAllByRole("button", { name: f.invoiceIt }))[0]!);
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/finance\/./));
    await g.press(f.number);
    await g.sees(f.numbered(`GK-${here().slice(0, 4)}-001`));
    await g.settled();
    // By itself it is counted beside the payment. Tied to it, once.
    const due = async () =>
      (await s.count("from g.things t join g.money m on m.id = (t.data->>'money')::uuid")) === 1;
    const tied = () => screen.getByLabelText(new RegExp(`^${f.payFor}`));
    const what = (tied() as HTMLSelectElement).value;
    expect(await due()).toBe(true);
    await hand.selectOptions(tied(), "");
    await g.settled();
    expect(await due()).toBe(false);
    await hand.selectOptions(tied(), what);
    await g.settled();
    expect(await due()).toBe(true);
    g.close();

    // The client pays, so the client reads it.
    const c = visit(s.server, { lang, as: PEOPLE.client });
    await c.press(new RegExp(`GK-${here().slice(0, 4)}-001`));
    expect(await screen.findByRole("article")).toHaveTextContent(
      // A French invoice, whoever reads it.
      like(dinars(1500, "fr")),
    );
    await c.press(f.back);
    await c.title(w.money.title);
  });

  it("a price is the studio's to change", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: F, path: "/next/finance?see=prices" });
    const { w } = v;
    const f = w.finance;
    await v.press(lang === "fr" ? /^Croissance/ : /^Growth/);
    const win = await v.window(f.plan);
    fireEvent.change(within(win).getByLabelText(f.planField.price), { target: { value: "3900" } });
    await v.press(w.studio.save, win);
    await v.press(like(dinars(3900, lang)));
    await v.settled();
    expect(await s.count("from g.things where kind = 'plan' and data->>'price' like '3900%'")).toBe(
      1,
    );
  });
});

describe("the sums", () => {
  const month = { reel: null, brand: "a", month: "m", made: "" };
  const base: Money = {
    ...{ what: "money", today: "2027-01-20", next: { invoice: "", quote: "" }, items: [] },
    payments: [
      ...[1, 2].map((n) => ({
        ...{ id: `p${n}`, month: "m", brand: "a", name: "2027-01", made: "2027-01-01T10:00:00Z" },
        ...{ label: n === 1 ? "deposit" : "balance", amount: 500, now: n === 1 },
        paid: n === 1 ? "2027-01-05" : null,
      })),
    ],
    shoots: [
      {
        ...{ id: "s", day: "2027-01-10", title: "", split: "reels" },
        costs: [
          { id: "c1", label: "Place", amount: 300, brand: null },
          { id: "c2", label: "Cups", amount: 30, brand: "b" },
        ],
        months: [
          { month: "m", brand: "a", n: 2 },
          { month: "n", brand: "b", n: 1 },
        ],
      },
    ],
  };
  it("a shoot is shared by its reels, and paying it counts once", () => {
    expect(leaves(base, "m")).toEqual({ price: 1000, extra: 0, costs: 0, shoot: 200, left: 800 });
    const paying: Money = {
      ...base,
      items: [
        {
          ...{ ...month, id: "l", kind: "line", dir: "out", label: "Place", amount: 300 },
          ...{ cost: "c1", paid: "2027-01-11", day: "2027-01-10" },
        },
      ],
    };
    expect(leaves(paying, "m").left).toBe(800);
    const moves = movesOf(paying);
    // The rest of the price isn't owed while nothing is ready.
    expect(moves.map((x) => x.id)).toEqual(["p1", "c2", "l"]);
    expect(monthOf(moves, "2027-01")).toEqual({
      ...{ in: 500, out: 300, kept: 200, owed: 0, due: 30, end: 170 },
    });
  });
  it("a total is to the millime", () => {
    const lines = [{ label: "x", qty: 3, unit: 0.1 }];
    expect(totalOf({ lines, less: 0.1, more: [{ label: "y", amount: 1 }] })).toBe(1.2);
  });
  it("a table opens in Excel, and nothing in it runs", () => {
    const rows = [["Taxi; night", '=HYPERLINK("x")', 12.5]];
    expect(csv(rows, "fr")).toBe(`\ufeff"Taxi; night";"'=HYPERLINK(""x"")";12,5\r\n`);
    expect(csv(rows, "en")).toBe(`\ufeff"Taxi; night","'=HYPERLINK(""x"")",12.5\r\n`);
  });
});
