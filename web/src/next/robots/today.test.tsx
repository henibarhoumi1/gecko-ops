import { screen, waitFor, within } from "@testing-library/react";
import { between, here, monthBy, plus, weeks } from "../day/day";
import { calendarDay } from "../words";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

// jsdom draws no picture. In a browser the file is cut to a square; here the square is given.
vi.mock("../base/photo", () => ({
  square: (f: File) =>
    f.type.startsWith("image/")
      ? Promise.resolve("data:image/jpeg;base64,AAAA")
      : Promise.reject(new Error("no")),
}));
beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});

describe("days", () => {
  it("are counted without clocks", () => {
    expect(plus("2027-02-28", 1)).toBe("2027-03-01");
    expect(between("2026-12-26", "2027-01-02")).toBe(7);
    expect([monthBy("2026-12", 1), monthBy("2027-01", -1)]).toEqual(["2027-01", "2026-12"]);
  });
  it("a month is whole weeks, from Monday", () => {
    const w = weeks("2027-02");
    expect([w.length, w[0]![0], w.at(-1)![6]]).toEqual([4, "2027-02-01", "2027-02-28"]);
    expect(weeks("2027-01")[0]![0]).toBe("2026-12-28");
  });
});

describe.each(LANGS)("the day, in %s", (lang) => {
  it(
    "says what waits, and a date goes in, is done, and comes back",
    { timeout: 60_000 },
    async () => {
      const s = await stage("full");
      const v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/" });
      const { w, hand } = v;
      await v.title(new RegExp(w.today.now));
      expect(
        (await screen.findAllByRole("link", { name: /Maison|Atelier|,/ })).length,
      ).toBeTruthy();

      await hand.click(screen.getByRole("link", { name: w.calendar.title }));
      await v.press(w.calendar.add);
      let win = await v.window(w.calendar.add);
      await v.press(w.calendar.save, win);
      await v.sees(w.calendar.needsName);
      await hand.type(within(win).getByLabelText(w.calendar.name), "Call Ines");
      await hand.type(within(win).getByLabelText(w.calendar.at), "10:00");
      await v.press(w.calendar.save, win);
      await v.sees(w.calendar.saved("Call Ines"));

      await hand.click(screen.getByRole("link", { name: w.today.title }));
      await v.press(/Call Ines/);
      win = await v.window(w.calendar.edit);
      await v.press(w.calendar.done, win);
      await waitFor(() => expect(screen.queryByRole("button", { name: /Call Ines/ })).toBeNull());
      expect(await s.count("from g.dates where done and at = '10:00'")).toBe(1);

      await hand.click(screen.getByRole("link", { name: w.calendar.title }));
      await v.press(/Call Ines/);
      await v.press(w.calendar.drop, await v.window(w.calendar.edit));
      const said = await screen.findByText(w.calendar.dropped("Call Ines"));
      await v.press(w.done.undo, said.closest<HTMLElement>(".note")!);
      expect(await screen.findByRole("button", { name: /Call Ines/ })).toBeInTheDocument();
      // Any day opens a new date on itself.
      await v.press(w.calendar.on(calendarDay(here(), lang, true)));
      win = await v.window(w.calendar.add);
      expect(within(win).getByLabelText<HTMLInputElement>(w.calendar.day).value).toBe(here());
    },
  );

  it("a photo goes on, and a client sees who they work with", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/" });
    const { w, hand } = v;
    await v.press(w.nav.you);
    await v.press(w.face.yours);
    const win = await v.window(w.face.yours);
    const file = within(win).getByLabelText(w.face.pick, { selector: "input" });
    await hand.upload(file, new File(["x"], "me.jpg", { type: "image/jpeg" }));
    await v.sees(w.face.saved);
    await waitFor(() =>
      expect(document.querySelector(".me img")?.getAttribute("src")).toMatch(/^data:image/),
    );
    expect(await s.count("from g.people where photo is not null")).toBe(1);
  });
});
