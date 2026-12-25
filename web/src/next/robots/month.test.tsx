import { screen, waitFor, within } from "@testing-library/react";
import { dayName, monthName, nextMonths } from "../words";
import { LANGS, PEOPLE, cleanDevice, path, stage, visit } from "./kit";

beforeEach(cleanDevice);

describe.each(LANGS)("a month, in %s", (lang) => {
  it("opens for a new brand, shows itself empty, and can be taken back", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    const w = v.w;
    await v.title(w.months.title);
    await v.press(w.months.new, screen.getByRole("main"));
    let box = await v.window(w.newMonth.title);
    await v.hand.click(within(box).getByRole("radio", { name: w.newMonth.another }));
    await v.press(w.newMonth.go, box);
    await v.sees(w.newMonth.needsBrand);
    await v.hand.type(within(box).getByLabelText(new RegExp(w.newMonth.brandName)), "دار الياسمين");
    const next = nextMonths(6)[2]!;
    await v.hand.click(within(box).getByRole("radio", { name: monthName(next, lang) }));
    await v.press(w.newMonth.go, box);

    await v.title(w.month.emptyTitle(monthName(next, lang, true)));
    await v.sees(w.month.empty);
    await v.sees(w.done.month(`دار الياسمين, ${monthName(next, lang, true)}`));
    expect(screen.queryByRole("dialog")).toBeNull();
    await v.settled();
    const here = path().split("/").pop();
    expect(
      await s.count("from g.months where id = $1 and name = $2 and not gone", [here, next]),
    ).toBe(1);
    await v.sees(w.log.month(w.log.you));
    // The brand runs its own way, and the month still comes after it.
    const row = screen.getByRole("link", {
      name: new RegExp(`دار الياسمين\\s*, ${monthName(next, lang, true)}`),
    });
    expect(row.querySelector("bdi")).toHaveTextContent("دار الياسمين");
    expect(row.querySelector("[dir]")).toBeNull();

    await v.press(w.done.undo);
    await v.title(w.months.title);
    expect(path()).toBe("/next/months");
    await waitFor(() => expect(screen.queryByText(/دار الياسمين/)).toBeNull());
    await v.settled();
    expect(await s.count("from g.months where id = $1 and not gone", [here])).toBe(0);
    expect(await s.count("from g.brands where name = 'دار الياسمين' and not gone")).toBe(0);

    // And the same name can be used again.
    await v.press(w.months.new, screen.getByRole("main"));
    box = await v.window(w.newMonth.title);
    expect(within(box).queryByText(/دار الياسمين/)).toBeNull();
  });

  it("opens a second month for a brand, and never the same one twice", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.producer });
    const w = v.w;
    await v.title(w.months.title);
    await v.press(w.months.new, screen.getByRole("main"));
    let box = await v.window(w.newMonth.title);
    const taken = nextMonths(6).find((m) => m === "2027-01") ?? nextMonths(6)[0]!;
    if (taken !== "2027-01")
      await s.server.db.query("update g.months set name = $1 where id = $2", [taken, s.month]);
    await v.store.refresh();
    await v.hand.click(within(box).getByRole("radio", { name: monthName(taken, lang) }));
    await v.press(w.newMonth.go, box);
    await v.sees(w.newMonth.exists("Maison Lumière", monthName(taken, lang, true)));
    const free = nextMonths(6)[4]!;
    await v.hand.click(within(box).getByRole("radio", { name: monthName(free, lang) }));
    await v.press(w.newMonth.go, box);
    await v.title(w.month.emptyTitle(monthName(free, lang, true)));
    await v.settled();
    expect(await s.count("from g.months where brand_id = $1 and not gone", [s.brand])).toBe(2);
    expect(await s.count("from g.brands")).toBe(1);

    // Typing the brand's name again finds the brand.
    await v.press(w.months.new, screen.getByRole("complementary", { name: "" }));
    box = await v.window(w.newMonth.title);
    await v.hand.click(within(box).getByRole("radio", { name: w.newMonth.another }));
    await v.hand.type(
      within(box).getByLabelText(new RegExp(w.newMonth.brandName)),
      "maison lumière",
    );
    await v.hand.click(
      within(box).getByRole("radio", { name: monthName(nextMonths(6)[5]!, lang) }),
    );
    await v.press(w.newMonth.go, box);
    await v.settled();
    expect(await s.count("from g.brands")).toBe(1);
  });

  it("somebody was faster: the no says so, and what is really there comes back", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    const w = v.w;
    await v.title(w.months.title);
    v.device.signal(false);
    const name = nextMonths(6)[3]!;
    await s.doing.press(PEOPLE.producer, "month", crypto.randomUUID(), { brand: s.brand, name });
    await v.press(w.months.new, screen.getByRole("main"));
    const box = await v.window(w.newMonth.title);
    await v.hand.click(within(box).getByRole("radio", { name: monthName(name, lang) }));
    await v.press(w.newMonth.go, box);
    await v.title(w.month.emptyTitle(monthName(name, lang, true)));
    v.device.signal(true);
    await v.sees(w.no.month_exists);
    await v.title(w.states.goneTitle);
    await v.press(w.states.back);
    await v.title(w.months.title);
    expect(await s.count("from g.months where name = $1", [name])).toBe(1);
  });

  it("a full month, as the founder: every reel, where it stands, in its own direction", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    const w = v.w;
    await v.reel("Three minutes");
    const reels = [...screen.getByRole("main").querySelectorAll<HTMLElement>("[data-reel]")];
    const status = w.write.status;
    const said = reels.map((r) => [
      within(r).getByRole("heading", { level: 3 }).textContent,
      r.querySelector(".w-status")!.textContent,
    ]);
    expect(said).toEqual([
      ["Three minutes", status.agreed],
      ["نصف وجه، ١٤ يوم", w.reel.edit],
      ["L’étagère de ma mère", status.back],
      ["Four things", status.sent],
      ["عندي ثلاثة دقايق والتاي على النار", status.sentIdea],
      ["Le cadeau qu’elle garde", status.idea],
      [expect.stringContaining("The six in the morning bathroom"), status.mine],
      ["Quatre ingrédients", status.mine],
      ["The jar, by the window", status.mine],
      ["", status.mine],
    ]);
    const arabic = screen.getByRole("heading", { level: 3, name: "نصف وجه، ١٤ يوم" });
    expect(arabic).toHaveAttribute("dir", "auto");
    expect(arabic).toHaveClass("ar");
    await v.hand.click(screen.getByRole("tab", { name: w.write.tabs.month }));
    expect(screen.getByRole("complementary", { name: w.month.details })).toHaveTextContent(
      "Yasmine",
    );
  });

  it("the client sees what was given to her, and only that", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.client });
    const w = v.w;
    await v.title(w.client.waitingTitle(2));
    const rows = [...screen.getByRole("main").querySelectorAll("li.re")];
    const on = w.client.yesOn(dayName(Date.now(), lang));
    expect(rows.map((r) => r.textContent)).toEqual([
      `Three minutes${on}${w.client.yes}`,
      `نصف وجه، ١٤ يوم${on}${w.client.yes}`,
      `L’étagère de ma mère${w.client.answered}`,
      `Four things${w.client.toRead}`,
      `عندي ثلاثة دقايق والتاي على النار${w.client.toRead}`,
      `Le cadeau qu’elle garde${on}${w.client.written}`,
      `${w.client.more(4)}${w.client.written}`,
    ]);
    // Nothing of the drafts reached her browser at all, on the screen or under it.
    const all = JSON.stringify(v.store.get());
    for (const hidden of ["The six in", "Quatre ingr", "The jar, by", "old label"])
      expect(all).not.toContain(hidden);
    expect(all).not.toContain("Sami");
  });

  it("the editor sees the months, and none of the doors that aren't theirs", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.editor, path: `/next/months/${s.month}` });
    const w = v.w;
    await v.reel("Three minutes");
    await v.hand.click(screen.getByRole("tab", { name: w.write.tabs.month }));
    expect(screen.getByRole("textbox", { name: w.write.toolbar })).toHaveAttribute(
      "contenteditable",
      "false",
    );
    expect(screen.queryByRole("button", { name: w.months.add })).toBeNull();
    expect(screen.queryByText(w.months.new)).toBeNull();
    expect(screen.queryByText(w.month.people)).toBeNull();
    expect(screen.queryByText(w.invite.go)).toBeNull();
    expect(screen.queryByText("Yasmine")).toBeNull();
    await v.press(w.nav.you);
    expect(screen.queryByText(w.me.broke)).toBeNull();
  });

  it("a month that isn't yours isn't there", async () => {
    const s = await stage("empty");
    const other = await s.doing.brand("Another brand", "2027-01");
    let v = visit(s.server, { lang, as: PEOPLE.client, path: `/next/months/${other.month}` });
    await v.sees(v.w.client.empty); // her own
    expect(path()).toBe("/next");
    expect(document.body.textContent).not.toContain("Another brand");
    v.close();
    v = visit(s.server, { lang, as: PEOPLE.editor, path: `/next/months/${other.month}` });
    await v.title(v.w.states.goneTitle);
  });

  it("Escape closes the window and the cursor goes back where it was", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.title(v.w.months.title);
    const button = within(screen.getByRole("main")).getByRole("button", { name: v.w.months.new });
    button.focus();
    await v.hand.keyboard("{Enter}");
    const box = await v.window(v.w.newMonth.title);
    expect(box).toHaveClass("still"); // from the keyboard: nothing moves
    box.dispatchEvent(new Event("cancel", { cancelable: true }));
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
    expect(button).toHaveFocus();
  });
});
