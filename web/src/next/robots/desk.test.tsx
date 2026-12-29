// The writing space, pressed and written on by robots, with the real database behind it.
import { screen, waitFor, within } from "@testing-library/react";
import { LANGS, PEOPLE, aWhile, cleanDevice, stage, visit, type Stage } from "./kit";
import { monthName } from "../words";
import { formatsOf, lengthOf } from "../write/formats";

beforeEach(cleanDevice);

const lines = async (s: Stage, reel?: string) => {
  const { rows } = await s.server.db.query<{ kind: string; text: string }>(
    `select kind, text from g.lines l where not gone and ($1::uuid is null or reel_id = $1)
     order by reel_id, kind <> 'title', pos, id`,
    [reel ?? null],
  );
  return rows.map((r) => `${r.kind}: ${r.text}`);
};
const reelOf = async (s: Stage) => {
  const { rows } = await s.server.db.query<Record<string, unknown>>(
    "select * from g.reels where not gone",
  );
  expect(rows).toHaveLength(1);
  return rows[0]!;
};
const month = (s: Stage) => `/next/months/${s.month}`;

describe.each(LANGS)("the writing space, in %s", (lang) => {
  it("from an empty page to an agreed script, by two people", async () => {
    const s = await stage("empty");
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
    let w = v.w;
    await v.title(w.month.emptyTitle(monthName("2027-01", lang, true)));
    await v.press(w.months.add, screen.getByRole("main"));
    const box = await v.window(w.write.start);
    await v.hand.click(within(box).getByRole("button", { name: new RegExp(w.write.scratch) }));
    await v.write("The kettle{Enter}She has until it boils.{Enter}{Enter}");
    // Enter on an empty line walks on to the next kind.
    await v.write("عندي ثلاثة دقايق{Enter}J’ai trois minutes.{Enter}{Enter}");
    await v.write(
      "The kettle on the flame.{Enter}{Enter}Le thé est sur le feu.{Enter}A secret{Tab}",
    );
    await v.write("{Shift Tab}{Shift Tab}{Shift Tab}{Shift Tab}{Shift Tab}");
    const page = [
      "title: The kettle",
      "idea: She has until it boils.",
      "hook: عندي ثلاثة دقايق",
      "hook: J’ai trois minutes.",
      "see: The kettle on the flame.",
      "say: Le thé est sur le feu.",
      "note: A secret",
    ];
    // Tab goes round the kinds, both ways.
    const kinds = (await v.page()).at(-1)!.split(":")[0];
    for (let i = 0; kinds !== "note" && i < 8 && (await v.page()).at(-1) !== page.at(-1); i++)
      await v.write("{Tab}");
    expect(await v.page()).toEqual(page);
    await v.settled();
    await waitFor(async () => expect(await lines(s)).toEqual(page));

    let reel = await v.reel("The kettle");
    await v.press(w.write.send, reel);
    await v.hand.click(
      within(reel).getByRole("menuitem", { name: new RegExp(w.write.sendAllLead) }),
    );
    await within(reel).findByText(w.write.status.sent);
    await v.settled();
    v.close();

    // She reads it. The private line never left Gecko.
    v = visit(s.server, { lang, as: PEOPLE.client });
    w = v.w;
    await v.press(w.read.open);
    await v.title("The kettle");
    expect(JSON.stringify(v.store.get())).not.toContain("A secret");
    await v.press("Le thé est sur le feu.");
    await v.press(w.read.change);
    const words = screen.getByRole("textbox", { name: w.read.wordsFor });
    expect(words).toHaveValue("Le thé est sur le feu.");
    await v.hand.clear(words);
    await v.hand.type(words, "Le thé chante déjà.");
    await v.press(w.read.ok);
    await v.press("The kettle on the flame.");
    await v.press(w.read.note);
    await v.hand.type(screen.getByRole("textbox", { name: w.read.noteFor }), "My own kettle?");
    await v.press(w.read.ok);
    await v.press(w.read.yesWith(2));
    await v.sees(w.read.thanks);
    await v.settled();
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
    w = v.w;
    reel = await v.reel("The kettle");
    await within(reel).findByText(w.write.todo(2, true));
    await v.press(w.write.take, reel);
    await waitFor(async () => expect(await v.page()).toContain("say: Le thé chante déjà."));
    await v.press(w.write.did, reel);
    // Everything she asked for is in, and nothing else changed: her yes holds by itself.
    await within(reel).findByText(w.write.status.agreed);
    await v.settled();
    expect(await reelOf(s)).toMatchObject({ step: "shoot", stand: "making" });

    // A word changes after the yes. Nothing moves by itself.
    await v.cursor("Le thé chante déjà.");
    await v.write(" Vite.");
    await within(reel).findByText(w.write.after(1));
    await v.settled();
    expect(await reelOf(s)).toMatchObject({ step: "shoot", stand: "making" });
    await v.press(w.write.fix, reel);
    await within(reel).findByText(w.write.status.fixed(1));
    await v.settled();
    expect(await s.count("from g.versions where kept_yes")).toBeGreaterThan(0);
  });

  it("starts from a format: the directions wait, and an empty line is never sent", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.producer, path: month(s) });
    const w = v.w;
    await v.title(w.month.emptyTitle(monthName("2027-01", lang, true)));
    await v.press(w.months.add, screen.getByRole("main"));
    const box = await v.window(w.write.start);
    const format = formatsOf(lang)[2]!;
    await v.hand.click(within(box).getByRole("button", { name: new RegExp(`^${format.name}`) }));
    await v.press(w.write.use, box);
    await v.write("Her hands{Enter}");
    const page = await v.page();
    expect(page.filter((l) => l.startsWith("see:"))).toHaveLength(format.beats.length);
    const reel = await v.reel("Her hands");
    expect(within(reel).getByText(format.beats[0]!.name, { selector: ".w-beat" })).toBeVisible();
    await v.settled();
    await waitFor(async () =>
      expect(await reelOf(s)).toMatchObject({ format: format.id, seconds: lengthOf(format) }),
    );
    // Only a name so far: there is nothing to send, and the page says so.
    await v.press(w.write.send, reel);
    await v.sees(w.no.needs_content);
    expect(await reelOf(s)).toMatchObject({ stand: "making" });
    await v.write("One pair of hands, no face.");
    await v.press(w.write.send, reel);
    await within(reel).findByText(w.write.status.sent);
    await v.settled();
    const { rows } = await s.server.db.query<{ n: number }>(
      "select jsonb_array_length(content) n from g.versions",
    );
    expect(rows).toEqual([{ n: 2 }]);
  });

  it("without signal: what is written stays on the page, survives the tab, and arrives", async () => {
    const s = await stage("full");
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
    await v.reel("Four things");
    v.device.signal(false);
    await v.cursor("We empty the jar on a table and name what’s inside.");
    await v.write(" Slowly.{Enter}And a second thought.");
    await v.sees(v.w.saved.waiting(1));
    await aWhile();
    v.close();
    v = visit(s.server, {
      lang,
      as: PEOPLE.founder,
      path: month(s),
    });
    await v.reel("Four things");
    await v.settled();
    await waitFor(async () =>
      expect(await lines(s, s.reels.sent)).toContain("idea: And a second thought."),
    );
    const after = await lines(s, s.reels.sent);
    expect(after).toContain("idea: We empty the jar on a table and name what’s inside. Slowly.");
    expect(after).toContain("idea: And a second thought.");
    expect(await v.page()).toEqual(expect.arrayContaining(after));
  });

  it("two people on one line: both are kept, and the page says so", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
    const w = v.w;
    const reel = await v.reel("Four things");
    const { rows } = await s.server.db.query<{ id: string; rev: number }>(
      "select id, rev from g.lines where reel_id = $1 and kind = 'idea'",
      [s.reels.sent],
    );
    v.device.signal(false);
    await v.cursor("We empty the jar on a table and name what’s inside.");
    await v.write(" By hand.");
    await s.server.call(PEOPLE.producer, "next_type", {
      p_id: crypto.randomUUID(),
      p_ops: [{ line: rows[0]!.id, reel: s.reels.sent, base: rows[0]!.rev, text: "Hers." }],
    });
    v.device.signal(true);
    await within(reel).findByText(w.write.clash);
    expect(within(reel).getByText("Hers.")).toBeVisible();
    expect(await v.page()).toContain(
      "idea: We empty the jar on a table and name what’s inside. By hand.",
    );
    await v.press(w.write.useThis, reel);
    await waitFor(() => expect(within(reel).queryByText(w.write.clash)).toBeNull());
    await v.settled();
    expect(await lines(s, s.reels.sent)).toContain("idea: Hers.");
    expect(await v.page()).toContain("idea: Hers.");
  });

  it("removed by mistake: a line, a whole reel, and back", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
    const w = v.w;
    const reel = await v.reel("Quatre ingrédients");
    const before = await v.page();
    await v.press(w.write.more, reel);
    await v.hand.click(within(reel).getByRole("menuitem", { name: new RegExp(w.write.asideLead) }));
    await v.sees(w.write.done.aside("Quatre ingrédients"));
    await waitFor(async () => expect((await v.page()).length).toBe(before.length - 3));
    await v.settled();
    expect(await s.count("from g.reels where gone")).toBe(1);
    const note = (await screen.findByText(w.write.done.aside("Quatre ingrédients"))).parentElement!;
    await v.press(w.done.undo, note);
    await v.reel("Quatre ingrédients");
    await v.settled();
    expect(await v.page()).toEqual(before);
    expect(await s.count("from g.reels where gone")).toBe(0);

    await v.cursor("De l’huile d’olive");
    await v.write("{Enter}Du miel");
    await v.settled();
    await v.write("{Ctrl z}");
    await waitFor(async () => expect(await v.page()).toEqual(before));
    await v.settled();
    await aWhile(700);
    await v.settled();
    expect(await lines(s, s.reels.carousel)).toEqual([
      "title: Quatre ingrédients",
      "idea: One slide each.",
      "slide: De l’huile d’olive",
    ]);
  });

  it("history: a page that was sent comes back whole", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
    const w = v.w;
    const reel = await v.reel("Four things");
    const before = await v.page();
    await v.cursor("Quatre.", s.reels.sent);
    await v.write(" Rien d’autre.");
    await within(reel).findByText(w.write.changed(1));
    await v.press(w.write.more, reel);
    await v.hand.click(within(reel).getByRole("menuitem", { name: new RegExp(w.write.pastLead) }));
    const box = await v.window(w.write.pastTitle);
    await v.press(w.write.bringBack, box);
    await waitFor(async () => expect(await v.page()).toEqual(before));
    await waitFor(() => expect(within(reel).queryByText(w.write.changed(1))).toBeNull());
  });

  it("the slash opens the kinds, the month lists its reels, and reading aloud measures", async () => {
    const s = await stage("full");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
    const w = v.w;
    const reel = await v.reel("Four things");
    await v.cursor("On a vidé le pot sur la table.", s.reels.sent);
    await v.write("{Enter}{/}");
    await v.hand.click(
      within(reel).getByRole("menuitem", { name: new RegExp(w.write.about.sound) }),
    );
    await v.write("A lid.");
    expect(await v.page()).toContain("sound: A lid.");

    await v.press(w.write.more, reel);
    await v.hand.click(within(reel).getByRole("menuitem", { name: new RegExp(w.write.aloudLead) }));
    const box = await v.window(w.write.aloud);
    await v.sees(w.write.aloudStart);
    await v.hand.keyboard("   ");
    await v.press(w.write.aloudKeep, box);
    await v.settled();
    expect(await s.count("from g.lines where about ? 'aloud'")).toBe(2);

    await v.hand.click(screen.getByRole("tab", { name: w.write.tabs.month }));
    const side = screen.getByRole("complementary", { name: w.month.details });
    await v.press("Quatre ingrédients", side);
    await v.write(" bis");
    expect(await v.page()).toContain("title: Quatre ingrédients bis");
  });

  it("somebody who only reads can press nothing, and sees everything given", async () => {
    const s = await stage("full");
    await s.server.db.query("update g.seats set decides = false where person_id = $1", [s.person]);
    const v = visit(s.server, { lang, as: PEOPLE.client });
    const w = v.w;
    await v.press(w.read.open);
    await v.title("Four things");
    await v.sees(w.read.only);
    expect(screen.getByRole("button", { name: "Quatre." })).toBeDisabled();
    expect(screen.queryByRole("button", { name: w.read.yesReel })).toBeNull();
  });
});
