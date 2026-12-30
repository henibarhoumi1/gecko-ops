import { screen, waitFor, within } from "@testing-library/react";
import { here, plus } from "../day/day";
import { nudgeText, type Nudge } from "../studio/nudge";
import { groupOf, nextOf } from "../studio/tasks";
import type { LabServer } from "../lab/server";
import { LANGS, PEOPLE, cleanDevice, path, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const F = PEOPLE.founder;
/** What the website does when somebody writes there. */
const wrote = (s: LabServer, brand: string, phone: string, message: string) =>
  s.db.query(
    "insert into public.leads (id, brand, channel, phone, extra) values (gen_random_uuid()::text, $1, 'Website', $2, jsonb_build_object('source', 'website', 'message', $3::text))",
    [brand, phone, message],
  );

describe("a task that comes back", () => {
  it("goes to its next day that isn't behind us", () => {
    expect(nextOf({ every: "day", day: "2027-01-01" }, "2027-01-05")).toBe("2027-01-06");
    expect(nextOf({ every: "week", day: "2027-01-04" }, "2027-01-12")).toBe("2027-01-18");
    expect(nextOf({ every: "month", day: "2027-01-31" }, "2027-01-31")).toBe("2027-02-28");
    expect(nextOf({ every: "two", day: null }, "2027-01-01")).toBe("2027-01-15");
  });
  it("stands with the others of its time", () => {
    const at = (day: string | null) => groupOf({ day }, "2027-01-10");
    expect(["2027-01-09", "2027-01-10", "2027-01-17", "2027-01-18", null].map(at)).toEqual([
      ...["late", "today", "soon", "later", "none"],
    ]);
  });
});
it("a message has its link alone on a line, in three languages", () => {
  const x: Nudge = {
    ...{ key: "k", brand: "b", name: "Maison Lumière", who: "Yasmine Ben", days: 3 },
    ...{ code: "maison-abc" },
    kind: "offer",
  };
  for (const t of ["tn", "fr", "en"] as const) {
    const lines = nudgeText(x, t, "https://g.test").split("\n");
    expect(lines[1]).toBe("https://g.test/for/maison-abc");
    expect(lines[0]).toContain("Yasmine");
    expect(lines[0]).not.toContain("Ben");
    for (const kind of ["reels", "pay"] as const)
      expect(nudgeText({ ...x, kind, n: 2, amount: 640 }, t, "https://g.test")).toContain(
        "\nhttps://g.test/next/\n",
      );
  }
});

describe.each(LANGS)("running the studio, in %s", (lang) => {
  it(
    "a task is given, stands on their day, is done, and comes back",
    { timeout: 60_000 },
    async () => {
      const s = await stage("empty");
      let v = visit(s.server, { lang, as: F, path: "/next/tasks" });
      const { w, hand } = v;
      const t = w.tasks;
      await v.sees(t.empty);
      await hand.type(screen.getByLabelText(t.quick), "Call the studio{Enter}");
      await v.sees(t.group.none);
      await v.press(t.add, document.querySelector<HTMLElement>(".top")!);
      const win = await v.window(t.add);
      const field = (label: string) => within(win).getByLabelText(new RegExp(`^${label}`));
      await v.press(w.studio.save, win);
      await v.sees(w.studio.bad.needs);
      await hand.type(field(t.field.title), "Send the sounds");
      await hand.selectOptions(field(t.field.who), "Sami");
      await hand.type(field(t.field.day), plus(here(), -1));
      await hand.selectOptions(field(t.field.every), "week");
      await hand.selectOptions(field(t.field.brand), s.brand);
      await v.press(w.studio.save, win);
      await v.sees(t.group.late);
      await v.settled();
      await hand.click(screen.getByRole("checkbox", { name: t.do("Call the studio") }));
      await v.sees(w.studio.taskDone("Call the studio"));
      await v.settled();
      expect(await s.count("from g.things where data->>'done' is not null")).toBe(1);

      // On the page of the day: late, and in somebody else's hands.
      await hand.click(screen.getByRole("link", { name: w.today.title }));
      await v.title(w.desk.late);
      await v.title(w.desk.others);
      expect(await screen.findByText(`${w.desk.tasks(1)}, ${w.desk.lateN(1)}`)).toBeInTheDocument();
      v.close();

      // Sami has it, and nothing of anybody else.
      v = visit(s.server, { lang, as: PEOPLE.editor, path: "/next/tasks" });
      await v.hand.click(await screen.findByRole("checkbox", { name: t.do("Send the sounds") }));
      await v.sees(w.studio.taskAgain("Send the sounds"));
      await v.sees(t.group.soon);
      expect(screen.queryByRole("group", { name: t.showOf })).toBeNull();
      await v.settled();
      expect(
        await s.count("from g.things where day = $1 and data->>'last' is not null", [
          plus(here(), 6),
        ]),
      ).toBe(1);
      await v.press(w.done.undo);
      await v.sees(t.group.late);
    },
  );

  it("a brand has its page, and its name can change", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: F, path: "/next/brands" });
    const { w, hand } = v;
    const b = w.brands;
    await waitFor(() => expect(document.querySelector(".br a")).not.toBeNull());
    await hand.click(document.querySelector<HTMLElement>(".br a")!);
    await v.title("Maison Lumière");
    expect(path()).toContain(`/brands/${s.brand}`);
    await v.sees("Yasmine");
    await v.press(b.write);
    const win = await v.window(b.who);
    await hand.type(within(win).getByLabelText(b.field.voice), "Warm, never loud");
    await hand.type(within(win).getByLabelText(b.field.phone), "+000 20 111 222");
    await v.press(w.studio.save, win);
    await v.sees("Warm, never loud");
    expect(await screen.findByRole("link", { name: w.nudge.go })).toHaveAttribute(
      "href",
      expect.stringContaining("20111222"),
    );
    await v.settled();
    await v.press(b.rename);
    const named = await v.window(b.rename);
    await hand.clear(within(named).getByLabelText(b.name));
    await hand.type(within(named).getByLabelText(b.name), "Maison Zéro");
    await v.press(w.studio.save, named);
    await v.title("Maison Zéro");
    await v.sees(new RegExp(w.log.brand_name(w.log.you)));
    const said = await screen.findByText(w.studio.saved("Maison Zéro"));
    await v.press(w.done.undo, said.closest<HTMLElement>(".note")!);
    await v.title("Maison Lumière");
  });

  it("a message from the website is on the list, even before the line rings", async () => {
    const s = await stage("full");
    await wrote(s.server, "Atelier Sable", "+000 33 444 555", "Three videos for our kiln");
    const v = visit(s.server, {
      ...{ lang, as: F, path: "/next/leads" },
      wire: () => ({ hear: () => () => {} }),
    });
    await v.title("Atelier Sable");
  });

  it(
    "the website writes, and nobody waits two days without a word",
    { timeout: 60_000 },
    async () => {
      const s = await stage("full");
      await wrote(s.server, "Atelier Sable", "+000 33 444 555", "Three videos for our kiln");
      await s.server.db.query(
        "insert into public.site_events (kind, count) values ('view', 41), ('wa_click', 2)",
      );
      await s.server.db.query("update g.reels set since = now() - interval '3 days'");
      const v = visit(s.server, { lang, as: F, path: "/next/" });
      const { w, hand } = v;
      const n = w.nudge;
      await v.sees(w.web.waiting(1));
      await v.sees(w.web.visits(41, 41));
      // The reels have waited for three days.
      await v.press(n.goTo("Maison Lumière"));
      const win = await v.window(n.goTo("Maison Lumière"));
      expect(within(win).getByLabelText<HTMLTextAreaElement>(n.text).value).toContain("/next/");
      await v.press(n.send, win);
      await v.sees(n.need);
      await hand.type(within(win).getByLabelText(n.number), "+000 20 111 222");
      const go = within(win).getByRole("link", { name: n.send });
      expect(go).toHaveAttribute("href", expect.stringMatching(/^https:\/\/wa\.me\/\d+\?text=/));
      go.addEventListener("click", (e) => e.preventDefault());
      await hand.click(go);
      await v.sees(w.studio.wrote("Maison Lumière"));
      await waitFor(() =>
        expect(screen.queryByRole("button", { name: n.goTo("Maison Lumière") })).toBeNull(),
      );
      await v.settled();
      expect(await s.count("from g.things where data->>'nudge' like 'reels %'")).toBe(1);

      await hand.click(screen.getByRole("link", { name: new RegExp(w.web.waiting(1)) }));
      await v.title("Atelier Sable");
      expect(await screen.findAllByText(/Three videos for our kiln/)).not.toHaveLength(0);
      expect(document.querySelector(".le")!.textContent).toContain(w.web.source);
      expect(await s.count("from g.leads where source = 'website'")).toBe(1);
      expect(await s.count("from public.leads")).toBe(1);
    },
  );
});
