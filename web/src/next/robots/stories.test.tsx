// Whole stories, from one end of the studio to the other, by the people who live them.
import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { dinars } from "../offer/address";
import { here } from "../day/day";
import { monthName, nextMonths } from "../words";
import "../pages/OfferPage";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

vi.mock("../offer/pdf", () => ({
  pictures: async (_: File, each: (...a: unknown[]) => Promise<void>) => {
    await each(1, 1, new Blob(["page 1"]), {});
    return [{ w: 1600, h: 900 }];
  },
  linksIn: async () => [[]],
}));
beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
HTMLMediaElement.prototype.pause = () => {};
HTMLMediaElement.prototype.load = () => {};
const F = PEOPLE.founder;
const like = (text: string) =>
  new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s/g, "\\s"));

describe.each(LANGS)("a story, in %s", (lang) => {
  it("a message on the website becomes a paid project", { timeout: 90_000 }, async () => {
    const s = await stage("empty");
    await s.server.db.query(
      "insert into public.leads (id, brand, channel, phone, extra) values ('w1', 'Atelier Sable', 'Website', '+000 33 444 555', $1)",
      [JSON.stringify({ source: "website", person: "Ines", message: "Can you film our kiln?" })],
    );
    let v = visit(s.server, { lang, as: F, path: "/next/" });
    const { w } = v;
    await v.hand.click(await screen.findByRole("link", { name: new RegExp(w.web.waiting(1)) }));
    await v.title("Atelier Sable");
    await v.press(w.leads.propose);
    const win = await v.window(w.offer.new);
    const field = (label: string) => within(win).getByLabelText<HTMLInputElement>(label);
    expect(field(w.newMonth.brandName).value).toBe("Atelier Sable");
    fireEvent.drop(win.querySelector("form")!, {
      dataTransfer: { files: [new File(["%PDF"], "p.pdf", { type: "application/pdf" })] },
    });
    await v.hand.clear(field(w.offer.title));
    await v.hand.type(field(w.offer.title), "The kiln");
    await v.hand.type(field(w.offer.price), "2000");
    await v.hand.type(field(w.offer.pay), "By transfer");
    await v.hand.click(within(win).getByRole("radio", { name: w.lang[lang] }));
    await v.press(w.offer.make, win);
    // The lead moved on, and the window with its link is still there.
    const ready = await v.window(w.offer.ready("Atelier Sable"));
    const said = within(ready).getByLabelText<HTMLTextAreaElement>(w.invite.message).value;
    const path = /\/for\/atelier-sable-[a-z0-9]{6}/.exec(said)![0];
    v.close();

    v = visit(s.server, { lang, path });
    await v.hand.type(await screen.findByLabelText(w.lead.yourName), "Ines");
    await v.hand.type(screen.getByLabelText(w.lead.phone), "33 444 555");
    await v.press(w.lead.yes);
    await v.sees(w.lead.thanks("Ines"));
    v.close();

    v = visit(s.server, { lang, as: F, path: "/next/sell" });
    await v.press(w.offer.arrived);
    const paid = await v.window(w.offer.paidTitle("Atelier Sable"));
    const month = nextMonths(2)[1]!;
    await v.hand.click(within(paid).getByRole("radio", { name: monthName(month, lang) }));
    await v.press(w.offer.openMonth, paid);
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/months\//));
    await v.settled();
    v.close();

    // Their space is there by itself, and the money in it is right: half came, half is to come.
    const { rows } = await s.server.db.query<{ id: string }>(
      "select id from g.brands where name = 'Atelier Sable' and not gone",
    );
    expect(rows).toHaveLength(1);
    v = visit(s.server, { lang, as: F, path: `/next/brands/${rows[0]!.id}/finance` });
    const half = async (what: string) =>
      expect((await screen.findByText(what)).previousElementSibling).toHaveTextContent(
        like(dinars(1000, lang)),
      );
    await half(w.space.paidAll);
    await half(w.space.dueAll);
    v.close();

    // And the phone that said yes opens it.
    const phone = visit(s.server, { lang, path });
    await phone.press(w.open.go);
    await waitFor(async () => expect(await phone.device.wire.who()).not.toBeNull());
    const who = await phone.device.wire.who();
    phone.close();
    const theirs = visit(s.server, { lang, as: who });
    await theirs.title(new RegExp(monthName(month, lang)));
  });

  it("a video goes from an editor to files that are paid for", { timeout: 90_000 }, async () => {
    const s = await stage("full");
    const NAME = "نصف وجه، ١٤ يوم";
    const row = () => screen.findByRole("button", { name: new RegExp(NAME) });
    const mp4 = (name: string) => new File(["video"], name, { type: "video/mp4" });
    await s.doing.press(F, "month_price", s.month, { price: 3000, deposit: 1500 });
    const people = await s.server.db.query<{ id: string }>(
      "select id from g.people where name = 'Sami'",
    );
    await s.server.db.query("update g.reels set editor_id = $1 where id = $2", [
      people.rows[0]!.id,
      s.reels.cut,
    ]);

    let v = visit(s.server, { lang, as: PEOPLE.editor, path: "/next/post" });
    const { w } = v;
    const p = w.post;
    await v.hand.click(await row());
    let win = await v.window(NAME);
    await v.press(p.start, win);
    await v.hand.upload(
      within(win).getByLabelText(w.cut.choose, { selector: "input" }),
      mp4("a.mp4"),
    );
    await v.press(p.look, win);
    await v.sees(p.waits);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.producer, path: `/next/brands/${s.brand}/post` });
    await v.hand.click(await row());
    win = await v.window(NAME);
    await v.press(p.good, win);
    await v.settled();
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.client });
    await v.hand.click(await row());
    await v.press(w.cut.yes);
    await v.settled();
    v.close();

    v = visit(s.server, { lang, as: F, path: "/next/post" });
    await v.hand.click(await row());
    win = await v.window(NAME);
    fireEvent.drop(win.querySelector(".cut-new .drop-in")!, {
      dataTransfer: { files: [mp4("final.mp4")] },
    });
    await v.press(w.cut.handOver, win);
    await v.sees(w.cut.handed);
    await v.settled();
    v.close();

    // The client sees that they are there, and that the second half opens them.
    v = visit(s.server, { lang, as: PEOPLE.client });
    await v.hand.click(await row());
    await v.sees(w.cut.balance);
    expect(
      screen.queryByRole("button", { name: w.files.downloadIt(`Maison Lumière, ${NAME}.mp4`) }),
    ).toBeNull();
    v.close();

    v = visit(s.server, { lang, as: F, path: `/next/brands/${s.brand}/finance` });
    for (const n of [1, 0]) {
      const wait = await screen.findAllByRole("button", { name: w.money.arrived });
      expect(wait).toHaveLength(n + 1);
      await v.hand.click(wait.at(-1)!);
      await v.settled();
      await waitFor(() =>
        expect(screen.queryAllByRole("button", { name: w.money.arrived })).toHaveLength(n),
      );
    }
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.client });
    await v.hand.click(await row());
    await screen.findByRole("button", { name: w.files.downloadIt(`Maison Lumière, ${NAME}.mp4`) });
  });

  it("the money of a project, from the quote to what is left", { timeout: 90_000 }, async () => {
    const s = await stage("empty");
    vi.stubGlobal("print", vi.fn());
    let v = visit(s.server, { lang, as: F, path: "/next/finance?see=papers" });
    const { w } = v;
    const f = w.finance;
    await v.press(f.new.quote);
    const win = await v.window(f.new.quote);
    await v.hand.type(within(win).getByLabelText(f.to), "Maison Lumière");
    await v.hand.click(
      within(win).getByRole("radio", { name: lang === "fr" ? "Présence" : "Presence" }),
    );
    await v.press(f.new.quote, win);
    await screen.findByRole("article");
    await v.press(f.number);
    await v.sees(f.numbered(`GK-D-${here().slice(0, 4)}-001`));
    await v.press(f.saidYes);
    await v.settled();
    v.close();

    // The project gets the price that was agreed. The first half comes in, and a day of crew goes out.
    v = visit(s.server, { lang, as: F, path: `/next/brands/${s.brand}/finance` });
    await v.press(f.price);
    const price = await v.window(f.priceOf);
    await v.hand.type(within(price).getByLabelText(f.price), "2999");
    await v.press(w.studio.save, price);
    await v.settled();
    await v.hand.click((await screen.findAllByRole("button", { name: w.money.arrived }))[0]!);
    await v.settled();
    const shows = async (what: string, n: number) =>
      waitFor(() =>
        expect(screen.getByText(what).previousElementSibling).toHaveTextContent(
          like(dinars(n, lang)),
        ),
      );
    await shows(w.space.paidAll, 1500);
    await shows(w.space.dueAll, 1499);
    await s.doing.press(F, "item", crypto.randomUUID(), {
      ...{ kind: "line", dir: "out", label: "Crew", amount: 499, month: s.month, day: here() },
      ...{ brand: s.brand, paid: here() },
    });
    v.close();

    // Finance says the same: what came in, what went out, and what the project leaves.
    v = visit(s.server, { lang, as: F, path: "/next/finance" });
    await shows(f.in, 1500);
    await shows(f.out, 499);
    await v.title(f.months);
    expect(screen.getByRole("link", { name: like(dinars(2500, lang)) })).toBeInTheDocument();
  });
});
