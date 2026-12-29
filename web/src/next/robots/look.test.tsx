// Gecko opens a client's month as that client: the same screens, and nothing pressed there counts.
import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { lookPath, lookedAt } from "../data/look";
import { WORDS } from "../words";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => (cleanDevice(), localStorage.clear()));

it("only a person's own address opens this page", () => {
  const id = crypto.randomUUID();
  expect(lookedAt(lookPath(id, id))).toBe(id);
  expect(lookedAt(`/next/as/${id}`)).toBe(id);
  for (const no of ["/next/as/", "/next/as/me", `/next/as/${id}x`, `/next/months/${id}`, "/next/"])
    expect(lookedAt(no), no).toBeNull();
});

describe.each(LANGS)("looking as a client, in %s", (lang) => {
  const w = WORDS[lang];
  it("the same page as theirs, and nothing leaves it", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    await s.server.call(PEOPLE.founder, "next_form_ask", { p_month: s.month, p_kind: "kitchen" });
    const all = "from g.events";
    const refs = "from g.refs";
    // What the client has in front of them.
    const theirs = visit(s.server, { lang, as: PEOPLE.client, path: `/next/months/${s.month}` });
    await screen.findByRole("button", { name: w.form.stepGo });
    const page = () => document.querySelector(".cl-page")!.textContent;
    const wanted = page();
    theirs.close();
    const before = [await s.count(all), await s.count(refs)];
    // Gecko finds the way in beside their name.
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    fireEvent.click(await screen.findByRole("tab", { name: w.write.tabs.month }));
    const way = await screen.findByRole("link", { name: w.look.openFor("Yasmine") });
    expect(way.getAttribute("href")).toBe(lookPath(s.person, s.month));
    v.close();
    v = visit(s.server, { lang, as: PEOPLE.founder, path: lookPath(s.person, s.month) });
    await screen.findByText(w.look.title("Yasmine"));
    await waitFor(() => expect(page()).toBe(wanted));
    // The questions are there to read. Nothing can be written in them.
    fireEvent.click(screen.getByRole("button", { name: w.form.stepGo }));
    const boxes = await screen.findAllByRole("textbox");
    boxes.forEach((b) => expect(b).toBeDisabled());
    fireEvent.click(screen.getByRole("button", { name: w.form.tellBack }));
    // An idea goes nowhere, and says so.
    fireEvent.click(screen.getByRole("link", { name: w.yours.brand }));
    await userEvent.type(await screen.findByLabelText(w.shelf.idea), "Mine");
    fireEvent.click(screen.getByRole("button", { name: w.shelf.send }));
    await screen.findByText(w.no.only_looking);
    // Nor does a yes, nor leaving.
    fireEvent.click(screen.getByRole("link", { name: w.yours.home }));
    fireEvent.click(await screen.findByRole("button", { name: w.read.open }));
    const yes = await waitFor(() => {
      const b = document.querySelector<HTMLButtonElement>(".cr-end .btn.main, .cr .btn.main");
      expect(b).not.toBeNull();
      return b!;
    });
    if (!yes.disabled) fireEvent.click(yes);
    fireEvent.click(await screen.findByRole("button", { name: w.nav.you }));
    fireEvent.click(await screen.findByRole("button", { name: w.me.out }));
    const sure = await screen.findByRole("dialog");
    fireEvent.click(within(sure).getByRole("button", { name: w.me.out }));
    await waitFor(() => expect(screen.getAllByText(w.no.only_looking).length).toBeGreaterThan(0));
    screen.getByText(w.look.title("Yasmine"));
    expect([await s.count(all), await s.count(refs)]).toEqual(before);
    expect(localStorage.getItem(`gecko-form-${s.month}`)).toBeNull();
    v.close();
    // A client who tries the address of somebody else gets a closed door.
    v = visit(s.server, { lang, as: PEOPLE.client, path: lookPath(s.person, s.month) });
    await screen.findByText(w.look.noTitle);
  });
});
