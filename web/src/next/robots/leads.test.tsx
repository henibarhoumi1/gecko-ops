import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { digits, isMobile, readList } from "../leads/leads";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const LIST = [
  {
    ...{
      name: "Atelier Un",
      niche: "Food",
      phone: "+216 20 000 001",
      due: "2026-01-05",
      rank: "A",
    },
    words: [
      { fr: "Bonjour Un", tn: "عسلامة", due: "2026-01-05", attach: "Page.pdf" },
      { fr: "Encore", after: 3 },
    ],
    more: [{ title: "Older", off: true, words: [{ fr: "Jamais" }] }],
  },
  { name: "Atelier Deux", niche: "Home", phone: "71 000 002", words: [{ fr: "Bonjour Deux" }] },
];
// jsdom can't read a file by itself.
const file = (x: unknown) =>
  Object.assign(new File([], "leads.json"), { text: () => Promise.resolve(JSON.stringify(x)) });

describe("a number and a list", () => {
  it("knows a mobile from a landline, and a list from anything else", () => {
    expect(digits("+216 20 000 001 (WhatsApp)")).toBe("21620000001");
    expect(digits("0033 7 61 00 00 00")).toBe("33761000000");
    expect([isMobile("20 000 001"), isMobile("71 000 002")]).toEqual([true, false]);
    expect(readList(JSON.stringify({ leads: LIST }))).toHaveLength(2);
    expect(["no", "{}", "[]", '[{"x":1}]'].map(readList)).toEqual([null, null, null, null]);
  });
});

describe.each(LANGS)("leads, in %s", (lang) => {
  it("go from a file to a message, an answer and a proposal", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const gecko = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/leads" });
    const { w, hand } = gecko;
    const l = w.leads;
    await gecko.sees(l.emptyTitle);
    await gecko.press(l.load);
    const win = await gecko.window(l.loadTitle);
    fireEvent.drop(within(win).getByRole("button", { name: l.loadDrop }), {
      dataTransfer: { files: [file("nothing")] },
    });
    await gecko.sees(l.loadBad);
    fireEvent.drop(within(win).getByRole("button", { name: l.loadDrop }), {
      dataTransfer: { files: [file({ leads: LIST })] },
    });
    await gecko.sees(l.loaded(2, 0));
    await hand.keyboard("{Escape}");

    // Today: the words, ready to go, in the language they are written in.
    await gecko.title("Atelier Un");
    const box = () => screen.getByRole<HTMLTextAreaElement>("textbox", { name: l.message(1, 2) });
    expect(box().value).toBe("عسلامة");
    await gecko.press(l.langs.fr);
    expect(box().value).toBe("Bonjour Un");
    expect(screen.getByRole("link", { name: l.whatsapp }).getAttribute("href")).toBe(
      "https://wa.me/21620000001?text=Bonjour%20Un",
    );
    expect(screen.queryByRole("button", { name: l.useThese })).toBeNull();
    await gecko.press(l.sent);
    await gecko.sees(l.sentToast("Atelier Un"));

    // Later they answer, and it becomes a proposal with their name on it.
    await hand.click(screen.getByRole("tab", { name: new RegExp(l.all) }));
    await hand.click(await screen.findByRole("button", { name: /Atelier Un/ }));
    await gecko.press(l.how.answered);
    await hand.type(screen.getByLabelText(l.words), "Combien ?");
    await gecko.press(l.keep);
    await waitFor(() => expect(screen.getAllByText(/Combien/).length).toBeGreaterThan(0));
    await gecko.press(l.propose);
    const offer = await gecko.window(w.offer.new);
    expect(within(offer).getByLabelText<HTMLInputElement>(w.newMonth.brandName).value).toBe(
      "Atelier Un",
    );
  });

  it("Claude gets an address, and somebody new gets a link", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const gecko = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/leads" });
    const { w, hand } = gecko;
    await gecko.press(w.claude.open);
    const win = await gecko.window(w.claude.title);
    await gecko.press(w.claude.make, win);
    const address = await within(win).findByLabelText<HTMLInputElement>(w.claude.copy);
    expect(address.value).toMatch(/\/api\/claude\/[\w-]{43}$/);
    await hand.keyboard("{Escape}");
    await hand.click(document.querySelector<HTMLElement>("button.me")!);
    await gecko.press(w.team.title);
    const team = await gecko.window(w.team.title);
    await gecko.press(w.team.add, team);
    await hand.type(within(team).getByLabelText(w.team.name), "Nour");
    await gecko.press(w.team.make, team);
    const text = await within(team).findByLabelText<HTMLTextAreaElement>(w.invite.message);
    expect(text.value).toContain("Nour");
    expect(text.value).toMatch(/https?:\/\//);
  });
});

it("on a phone it is the list or the lead, never both", { timeout: 60_000 }, async () => {
  const s = await stage("empty");
  vi.stubGlobal("matchMedia", (q: string) => ({
    ...{ matches: q.includes("720"), addEventListener: vi.fn(), removeEventListener: vi.fn() },
  }));
  const v = visit(s.server, { lang: "en", as: PEOPLE.founder, path: "/next/leads" });
  const { w, hand } = v;
  const l = w.leads;
  await v.press(l.load);
  const win = await v.window(l.loadTitle);
  fireEvent.drop(within(win).getByRole("button", { name: l.loadDrop }), {
    dataTransfer: { files: [file({ leads: LIST })] },
  });
  await v.sees(l.loaded(2, 0));
  await hand.keyboard("{Escape}");
  await hand.click(await screen.findByRole("tab", { name: new RegExp(l.all) }));
  expect(screen.queryByRole("heading", { level: 1 })).toBeNull();
  await v.press(/Atelier Deux/);
  await v.title("Atelier Deux");
  expect(screen.queryByRole("button", { name: /Atelier Un/ })).toBeNull();
  await v.press(l.list);
  expect(await screen.findByRole("button", { name: /Atelier Un/ })).toBeVisible();
  vi.unstubAllGlobals();
});
