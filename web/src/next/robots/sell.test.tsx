import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { Offline } from "../data/wire";
import { codeFor, codeIn, readName, usualDeposit } from "../offer/address";
import { monthName, nextMonths, offerMessage } from "../words";
import "../pages/OfferPage";
import { LANGS, PEOPLE, cleanDevice, stage, visit, type Stage } from "./kit";

// jsdom has no canvas. The pages come out of a real PDF in the browser; here they are given.
vi.mock("../offer/pdf", () => ({
  pictures: async (file: File, each: (...a: unknown[]) => Promise<void>) => {
    if (file.name.includes("broken"))
      throw Object.assign(new Error("no"), { name: "InvalidPDFException" });
    for (const n of [1, 2]) await each(n, 2, new Blob([`page ${n}`]), {});
    return [
      { w: 1600, h: 900 },
      { w: 1600, h: 900 },
    ];
  },
  linksIn: async () => [[{ x: 0, y: 0, w: 0.5, h: 0.5, url: "https://www.tiktok.com/@test" }], []],
}));
const pdf = (name = "Maison Test x Gecko - Collaboration proposal.pdf") =>
  new File(["%PDF"], name, { type: "application/pdf" });
beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});

const one = async (s: Stage, more: object = {}) => {
  const id = crypto.randomUUID();
  const code = codeFor("Maison Lumière");
  await s.doing.press(PEOPLE.founder, "offer", id, {
    ...{ brand: s.brand, code, title: "Janvier", lang: "fr", file: "shelf" },
    ...{ pages: [{ w: 16, h: 9 }], price: 2999, deposit: 1500, pay: "Virement, sur demande" },
    ...more,
  });
  return { id, path: `/for/${code}` };
};

describe.each(LANGS)("a proposal, in %s", (lang) => {
  it("goes from a dropped document to an open month", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const gecko = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/sell" });
    const { w, hand } = gecko;
    await gecko.sees(w.offer.empty);
    await gecko.press(w.offer.new);
    const win = await gecko.window(w.offer.new);
    const field = (label: string) => within(win).getByLabelText<HTMLInputElement>(label);
    await gecko.press(w.offer.make, win);
    await gecko.sees(w.offer.needsFile);

    fireEvent.drop(win.querySelector("form")!, { dataTransfer: { files: [pdf()] } });
    expect(field(w.newMonth.brandName).value).toBe("Maison Test");
    expect(field(w.offer.title).value).toBe("Collaboration proposal");
    await hand.type(field(w.offer.price), "2999");
    expect(field(w.offer.deposit).value).toBe("1500");
    await hand.type(field(w.offer.pay), "By transfer");
    await hand.click(within(win).getByRole("radio", { name: w.lang[lang] }));
    await gecko.press(w.offer.make, win);

    const ready = await gecko.window(w.offer.ready("Maison Test"));
    const message = within(ready).getByLabelText<HTMLTextAreaElement>(w.invite.message).value;
    const path = /\/for\/maison-test-[a-z0-9]{6}$/.exec(message)![0];
    await gecko.press(w.done.close, ready);
    await gecko.sees(w.offer.unopened);
    gecko.close();

    // The lead, on their phone. They have no login and make none.
    const lead = visit(s.server, { lang: lang === "fr" ? "en" : "fr", path });
    await lead.title("Collaboration proposal"); // in the language it was made for
    await lead.title(w.lead.agree);
    expect(screen.getAllByRole("img", { name: /^Page/ })).toHaveLength(2);
    expect(screen.queryByText("By transfer")).toBeNull();
    await lead.press(w.lead.yes);
    await lead.sees(w.lead.needsName);
    await hand.type(screen.getByLabelText(w.lead.yourName), "Yasmine");
    await hand.type(screen.getByLabelText(w.lead.phone), "20 000 000");
    await lead.press(w.lead.yes);
    await lead.sees(w.lead.thanks("Yasmine"));
    await lead.title(w.form.title);
    await lead.sees("By transfer");
    lead.close();

    const back = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/sell" });
    await back.sees(/Yasmine/);
    await back.press(w.offer.arrived);
    const paid = await back.window(w.offer.paidTitle("Maison Test"));
    const month = nextMonths(2)[1]!;
    await hand.click(within(paid).getByRole("radio", { name: monthName(month, lang) }));
    await back.press(w.offer.openMonth, paid);
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/months\//));
    await back.settled();
    back.close();
    expect(await s.count("from g.money where paid_on is not null and amount = 1500")).toBe(1);

    const again = visit(s.server, { lang, path });
    await again.sees(w.lead.monthReady);
    await again.press(w.open.go);
    await waitFor(async () => expect(await again.device.wire.who()).not.toBeNull());
    again.close();
    const inside = visit(s.server, { lang, as: await again.device.wire.who() });
    await inside.title(new RegExp(monthName(month, lang)));
  });

  it("a wrong address, a closed one, and no signal each say what to do", async () => {
    const s = await stage("empty");
    const { id, path } = await one(s, { lang });
    const wrong = visit(s.server, { lang, path: "/for/maison-lumiere-zzzzzz" });
    await wrong.title(wrong.w.lead.goneTitle);
    wrong.close();
    await s.doing.press(PEOPLE.founder, "offer_shut", id);
    const shut = visit(s.server, { lang, path });
    await shut.title(shut.w.lead.closedTitle);
    expect(screen.queryByText(/2.?999/)).toBeNull();
    shut.close();
    await s.doing.press(PEOPLE.founder, "offer_open", id);
    const off = visit(s.server, {
      lang,
      path,
      wire: (real) => ({
        call: (...a) => (down ? Promise.reject(new Offline()) : real.call(...a)),
      }),
    });
    await off.title(off.w.no.offline);
    down = false;
    await off.press(off.w.lead.again);
    await off.title("Janvier");
  });

  it("a yes whose answer got lost counts once, and another phone learns nothing", async () => {
    const s = await stage("empty");
    const { path } = await one(s, { lang });
    const v = visit(s.server, { lang, path });
    await v.hand.type(await screen.findByLabelText(v.w.lead.yourName), "Yasmine");
    await v.hand.type(screen.getByLabelText(v.w.lead.phone), "20 000 000");
    await waitFor(() => expect(v.device.calls.some((c) => c.door === "lead_seen")).toBe(true));
    v.device.lose(1);
    await v.press(v.w.lead.yes);
    await v.sees(v.w.lead.thanks("Yasmine"));
    expect(await s.count("from g.offers where yes_at is not null")).toBe(1);
    v.close();
    localStorage.clear();
    const other = visit(s.server, { lang, path });
    await other.sees(other.w.lead.somebody);
    expect(screen.queryByText(/Yasmine|Virement/)).toBeNull();
  });
});
let down = true;
beforeEach(() => void (down = true));

it("a file that isn't a readable PDF says so, and an editor has no such page", async () => {
  const s = await stage("empty");
  const v = visit(s.server, { lang: "en", as: PEOPLE.founder, path: "/next/sell" });
  await v.press(v.w.offer.new);
  const win = await v.window(v.w.offer.new);
  const drop = (f: File) =>
    fireEvent.drop(win.querySelector("form")!, { dataTransfer: { files: [f] } });
  drop(new File(["x"], "photo.png", { type: "image/png" }));
  await v.sees(v.w.offer.onlyPdf);
  await v.press(v.w.done.close, win);
  fireEvent.drop(screen.getByRole("main"), {
    dataTransfer: { files: [pdf("Maison Test x Gecko - broken.pdf")] },
  });
  await v.press(v.w.offer.make);
  await v.sees(v.w.offer.unreadable);
  expect(await s.count("from g.offers")).toBe(0);
  v.close();
  const editor = visit(s.server, { lang: "en", as: PEOPLE.editor, path: "/next/sell" });
  await waitFor(() => expect(location.pathname).toMatch(/^\/next\/?$/));
  expect(screen.queryByText(editor.w.offer.sell)).toBeNull();
});

describe("the address", () => {
  it("carries the brand's name, and something nobody can guess", () => {
    expect(codeFor("Café Lumière & Fils")).toMatch(/^cafe-lumiere-fils-[a-z2-9]{6}$/);
    expect(codeFor("مقهى")).toMatch(/^gecko-[a-z2-9]{6}$/);
    expect(codeFor("Test")).not.toBe(codeFor("Test"));
    const code = codeFor("x".repeat(300));
    expect(codeIn(`/for/${code}`)).toBe(code);
    expect(codeIn("/for/")).toBeNull();
    expect(codeIn("/next/for/abcdefgh")).toBeNull();
  });
  it("the file's name says whose it is", () => {
    const read = (f: string) => Object.values(readName(f));
    expect(read("Maison Test x Gecko - Collaboration proposal.pdf")).toEqual([
      "Maison Test",
      "Collaboration proposal",
    ]);
    expect(read("Gecko x Maison Test.pdf")).toEqual(["Maison Test", ""]);
    expect(read("Maison Test - Proposal.PDF")).toEqual(["Maison Test", "Proposal"]);
    expect(read("scan_001.pdf")).toEqual(["", ""]);
  });
  it("small jobs are paid at once, the others half", () => {
    expect([490, 1290, 2999, 3699].map(usualDeposit)).toEqual([490, 1290, 1500, 1850]);
  });
  it("the message has the link alone on its line", () => {
    for (const lang of LANGS)
      expect(offerMessage(lang, "Maison", "https://x/for/y").split("\n")[1]).toBe(
        "https://x/for/y",
      );
  });
});

describe.each(LANGS)("after the document, in %s", (lang) => {
  const sheet = { w: 16, h: 9 };
  const spot = { x: 0.1, y: 0.2, w: 0.3, h: 0.1 };
  it("its links open, and nothing that isn't a link does", async () => {
    const s = await stage("empty");
    const links = [
      { ...spot, url: "https://www.instagram.com/reel/test" },
      { ...spot, url: "javascript:alert(1)" },
    ];
    const { path } = await one(s, { lang, pages: [{ ...sheet, links }, sheet] });
    const v = visit(s.server, { lang, path });
    const link = await screen.findByRole("link", { name: v.w.lead.linkTo("instagram.com") });
    expect(link).toHaveAttribute("href", links[0]!.url);
    expect(link).toHaveAttribute("target", "_blank");
    expect(link).toHaveStyle({ left: "10%", top: "20%", width: "30%", height: "10%" });
    expect(document.querySelectorAll(".sheet a")).toHaveLength(1);
    await v.sees(v.w.lead.linkHint);
  });
  it("one made before links were kept finds them in the document itself", async () => {
    const s = await stage("empty");
    const { path } = await one(s, { lang, pages: [sheet, sheet] });
    const v = visit(s.server, { lang, path });
    await screen.findByRole("link", { name: v.w.lead.linkTo("tiktok.com") });
  });
  it("fills the screen, from the button or from a page, and closes", async () => {
    const s = await stage("empty");
    const { path } = await one(s, { lang, pages: [sheet, sheet] });
    const v = visit(s.server, { lang, path });
    await v.press(v.w.lead.full);
    const full = await v.window(v.w.lead.full);
    expect(within(full).getByText("1 / 2")).toBeTruthy();
    await v.press(v.w.done.close, full);
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
    await v.hand.click(screen.getByRole("img", { name: v.w.lead.page(2, 2) }));
    expect(within(await v.window(v.w.lead.full)).getByText("2 / 2")).toBeTruthy();
  });

  it("a yes opens the questions, and Gecko reads the answers", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const { path } = await one(s, { lang });
    const v = visit(s.server, { lang, path });
    const f = v.w.form;
    expect(screen.queryByText(f.title)).toBeNull();
    await v.hand.type(await screen.findByLabelText(v.w.lead.yourName), "Yasmine");
    await v.hand.type(screen.getByLabelText(v.w.lead.phone), "20 000 000");
    await v.press(v.w.lead.yes);
    await v.title(f.title);
    await v.press(f.send);
    await v.sees(f.empty);

    // The signal drops in the middle of an answer: it waits on the phone.
    v.device.signal(false);
    await v.hand.type(screen.getByLabelText(f.ask.oneline), "Bread, at night");
    await v.hand.click(screen.getByRole("button", { name: f.pick.feel!.warm }));
    await v.hand.click(screen.getByRole("button", { name: f.pick.goal!.sales }));
    await v.hand.click(screen.getByRole("button", { name: f.pick.goal!.visits }));
    await waitFor(() => expect(screen.getByRole("status")).toHaveTextContent(f.waiting));
    v.close();

    // The same phone, later.
    const again = visit(s.server, { lang, path });
    expect(await screen.findByLabelText(f.ask.oneline)).toHaveValue("Bread, at night");
    await waitFor(async () =>
      expect(await s.count("from g.offers where form->>'oneline' = 'Bread, at night'")).toBe(1),
    );
    await again.press(f.doc);
    await again.title("Janvier");
    await again.press(f.tab);
    expect(await screen.findByLabelText(f.ask.oneline)).toHaveValue("Bread, at night");
    await again.press(f.send);
    await again.sees(f.sent);
    expect(await s.count("from g.offers where form_done is not null")).toBe(1);
    again.close();

    const gecko = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/sell" });
    await gecko.sees(new RegExp(f.so(3, 21)));
    await gecko.press(f.read);
    const win = await gecko.window(f.readOf("Maison Lumière"));
    within(win).getByText("Bread, at night");
    within(win).getByText(f.pick.goal!.visits!);
    expect(within(win).queryByText(f.pick.goal!.sales!)).toBeNull();
    gecko.close();

    // The address alone, on another phone, shows no question and no answer.
    localStorage.clear();
    const other = visit(s.server, { lang, path });
    await other.sees(other.w.lead.somebody);
    expect(screen.queryByText(f.step)).toBeNull();
  });
});
