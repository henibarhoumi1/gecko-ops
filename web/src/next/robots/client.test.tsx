// The client's month around the reels: the day it is filmed, what they agreed and when, and changing their mind in time.
import { screen, waitFor, within } from "@testing-library/react";
import { calendarDay, dayName, monthName } from "../words";
import { LANGS, PEOPLE, aWhile, cleanDevice, stage, visit } from "./kit";

beforeEach(cleanDevice);
const inDays = (n: number) => {
  const d = new Date(Date.now() + n * 86_400_000);
  return [d.getFullYear(), d.getMonth() + 1, d.getDate()]
    .map((x) => String(x).padStart(2, "0"))
    .join("-");
};

describe.each(LANGS)("the client's month, in %s", (lang) => {
  it("the shoot: chosen once by the founder, read by the client, taken back with one press", async () => {
    const s = await stage("empty");
    const day = inDays(9);
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    let w = v.w;
    await v.sees(w.shoot.none);
    await v.press(w.shoot.set);
    let box = await v.window(w.shoot.title);
    await v.press(w.shoot.save, box);
    await v.sees(w.shoot.needsDay);
    const type = async (label: string, text: string) => {
      const input = within(box).getByLabelText(new RegExp(`^${label}`));
      await v.hand.clear(input);
      await v.hand.type(input, text);
    };
    await type(w.shoot.day, day);
    await type(w.shoot.at, "09:30");
    await type(w.shoot.place, "La Marsa");
    await type(w.shoot.ready, "Two jars{Enter}{Enter}  الطاولة الكبيرة ");
    await v.press(w.shoot.save, box);
    await v.sees(w.shoot.when(calendarDay(day, lang), "09:30"));
    await v.sees(w.log.shoot(w.log.you));
    await v.settled();
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.client });
    w = v.w;
    await v.sees(w.shoot.when(calendarDay(day, lang), "09:30"));
    await v.sees("La Marsa");
    const list = screen.getByRole("heading", { level: 3, name: w.shoot.forYou })
      .nextElementSibling as HTMLElement;
    expect(
      within(list)
        .getAllByRole("listitem")
        .map((x) => x.textContent),
    ).toEqual(["Two jars", "الطاولة الكبيرة"]);
    // Writing to Gecko carries the brand and the month.
    const write = screen.getByRole("link", { name: w.client.write }) as HTMLAnchorElement;
    const text = new URL(write.href).searchParams.get("text")!;
    expect(text).toContain("Maison Lumière");
    expect(text).toContain(monthName("2027-01", lang));
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.producer, path: `/next/months/${s.month}` });
    await v.press(w.shoot.change);
    box = await v.window(w.shoot.title);
    await v.press(w.shoot.clear, box);
    await v.sees(w.shoot.none);
    await v.press(w.done.undo, screen.getByText(w.shoot.saved).parentElement!);
    await v.sees(w.shoot.when(calendarDay(day, lang), "09:30"));
    await v.settled();
    await aWhile(300);
    await v.sees(w.shoot.when(calendarDay(day, lang), "09:30"));
    expect(await s.count("from g.shoots where jsonb_array_length(ready) = 2")).toBe(1);
  });

  it("a day that has passed asks for nothing any more", async () => {
    const s = await stage("empty");
    await s.server.call(PEOPLE.founder, "next_press", {
      p_id: crypto.randomUUID(),
      p_what: "shoot",
      p_on: s.month,
      p_data: { day: inDays(-2), ready: ["Two jars"] },
    });
    const v = visit(s.server, { lang, as: PEOPLE.client });
    await v.sees(v.w.client.write);
    expect(screen.queryByText("Two jars")).toBeNull();
  });

  it("what she agreed, with its day, and a change of mind before it is filmed", async () => {
    const s = await stage("full");
    let v = visit(s.server, { lang, as: PEOPLE.client });
    let w = v.w;
    await v.title(w.client.waitingTitle(2));
    expect(
      screen.getAllByText(w.client.yesOn(dayName(Date.now(), lang))).length,
    ).toBeGreaterThanOrEqual(2);
    // Filmed already: she can read it, not change it.
    await v.press(`${w.client.yes}, نصف وجه، ١٤ يوم`);
    await v.sees(w.read.agreed);
    expect(screen.queryByRole("button", { name: w.read.reopen })).toBeNull();
    // The phone's own way back closes the reel, and stays in the app.
    expect(location.search).toContain("open=reel.");
    history.back();
    await waitFor(() => expect(location.search).toBe(""));
    await v.title(w.client.waitingTitle(2));
    expect(screen.queryByRole("button", { name: w.read.back })).toBeNull();

    await v.press(`${w.client.yes}, Three minutes`);
    await v.press(w.read.reopen);
    await v.sees(w.read.reopenLead);
    await v.press(w.read.keepYes);
    expect(screen.queryByText(w.read.reopenLead)).toBeNull();
    await v.press(w.read.reopen);
    const { rows } = await s.server.db.query<{ text: string }>(
      "select text from g.lines where reel_id = $1 and kind = 'idea'",
      [s.reels.agreed],
    );
    await v.press(rows[0]!.text);
    await v.press(w.read.note);
    await v.hand.type(screen.getByRole("textbox", { name: w.read.noteFor }), "In my own kitchen?");
    await v.press(w.read.ok);
    await v.press(w.read.again);
    await v.sees(w.read.thanks);
    await v.settled();
    const { rows: after } = await s.server.db.query(
      "select step, stand from g.reels where id = $1",
      [s.reels.agreed],
    );
    expect(after).toEqual([{ step: "script", stand: "change" }]);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    w = v.w;
    const reel = await v.reel("Three minutes");
    await within(reel).findByText("In my own kitchen?");
    await within(reel).findByText(w.write.todo(1, false));
    await waitFor(() => expect(within(reel).getByText(w.write.status.back)).toBeVisible());
  });
});
