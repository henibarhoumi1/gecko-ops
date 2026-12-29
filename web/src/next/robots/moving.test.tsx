import { screen, waitFor, within } from "@testing-library/react";
import { oldCampaign, oldStudio } from "../lab/people";
import { alike, guess, pagesText, type Latest } from "../studio/moving";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const F = PEOPLE.founder;

describe("which reel a video is", () => {
  it("reads past the code in front, and past what every title has", () => {
    expect(alike("V11 The White Jar Test", "The White Jar Test")).toBe(1);
    expect(alike("V13 A Message That Says It All", "A Voice Note That Says It All")).toBeLessThan(
      1,
    );
    expect(alike("V02 The Couple", "The Neighbour")).toBe(0);
  });
  it("two videos of one script: the closest has it, the other gets its own", () => {
    const reel = (id: string, title: string, own = false) => ({ id, title, own });
    const video = (id: string, title: string, reel: string | null = null) =>
      ({ id, title, reel }) as Latest["videos"][number];
    const all = {
      videos: [
        video("a", "V04A When Clay Becomes a Bowl"),
        video("b", "V04B When Clay Becomes a Bowl, The Expert"),
        video("c", "V05 The Shelf", "r3"),
        video("d", "V06 The Shelf Again"),
      ],
      reels: [
        reel("r1", "When Clay Becomes a Bowl"),
        reel("r2", "Something Else"),
        reel("r3", "The Shelf"),
      ],
    };
    expect(guess(all)).toEqual({ a: "r1" });
  });
});
it("pages of the old app are kept as plain text", () => {
  const at = "2026-11-02T10:00:00Z";
  const page = { id: "p", title: "Rules", at, by: "Heni", brand: null };
  const table = [
    ["What", "Price"],
    ["A | B", "3"],
  ];
  const blocks = [
    { type: "todo", text: "Lens", checked: true },
    null,
    { type: "table", rows: table },
  ];
  expect(pagesText([{ ...page, blocks }])).toBe(
    "# Rules\n\n2026-11-02, Heni\n\n- [x] Lens\n\n| What | Price |\n| --- | --- |\n| A \\| B | 3 |",
  );
});

describe.each(LANGS)("moving in, in %s", (lang) => {
  it("people, money and tasks, once, and back again", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    await oldStudio(s.server);
    const v = visit(s.server, { lang, as: F, path: "/next/moving" });
    const { w } = v;
    const m = w.move;
    await v.sees(m.there(5, 0));
    await v.press(m.bringOf(m.people));
    await v.sees(m.came(5, 0));
    await v.sees(m.there(5, 5));
    expect(screen.queryByRole("button", { name: m.bringOf(m.people) })).toBeNull();
    await v.press(m.bringOf(m.money));
    await v.sees(m.came(3, 0));
    await v.press(m.bringOf(m.tasks));
    await v.sees(m.came(1, 0));
    await v.settled();
    expect(await s.count("from g.things where data ? 'gender'")).toBe(0);
    // The last press goes back, and can be made again.
    const undo = await screen.findAllByRole("button", { name: w.done.undo });
    await v.hand.click(undo.at(-1)!);
    await v.sees(m.there(1, 0));
    v.close();
    const b = visit(s.server, { lang, as: F, path: "/next/book/models" });
    await b.press(/Selma/);
    const card = await b.window(w.book.edit.person);
    expect(within(card).getByLabelText(new RegExp(`^${w.book.field.price}`))).toHaveValue("300");
    b.close();
    const p = visit(s.server, { lang, as: PEOPLE.producer, path: "/next/moving" });
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/?$/));
    p.close();
  });

  it("the latest of a campaign, on the reels the founder says", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    await oldCampaign(s.server);
    let v = visit(s.server, { lang, as: F });
    const { w } = v;
    const m = w.move;
    await v.press(w.bring.open);
    await v.press(w.bring.go, await v.window(w.bring.title));
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/months\//));
    await v.settled();
    v.close();
    await s.server.db.query(
      "insert into public.cuts (id, workspace_id, client_id, project_id, title, status, version, position) select gen_random_uuid(), workspace_id, client_id, project_id, 'V03 One Bowl, One Breath', 'approved', 1, 3 from public.cuts limit 1",
    );
    await s.server.db.query(
      "insert into public.cut_versions (cut_id, version, path, seconds) select id, 1, 'studio/old/' || id || '/v1.mp4', 6 from public.cuts where position = 3",
    );
    await s.server.db.query("update public.cuts set approved_version = 1 where position = 3");
    v = visit(s.server, { lang, as: F, path: "/next/moving" });
    await v.press(/Atelier Sable/);
    const win = await v.window(m.latestTitle);
    const pick = await within(win).findByLabelText(/V03/);
    expect(within(pick).getByRole("option", { name: "One bowl, one breath" })).toHaveProperty(
      "selected",
      true,
    );
    await v.press(m.latest, win);
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
    await v.settled();
    expect(
      await s.count(
        "from g.reels r join g.lines l on l.reel_id = r.id and l.kind = 'title' where l.text = 'One bowl, one breath' and r.step = 'ready'",
      ),
    ).toBe(1);
  });

  it("what was set aside comes back, and the studio sets its days", async () => {
    const s = await stage("full");
    const id = crypto.randomUUID();
    await s.doing.press(F, "item", id, { kind: "person", name: "Somebody Else", is: ["model"] });
    await s.doing.press(F, "item_drop", id);
    const v = visit(s.server, { lang, as: F, path: "/next/settings" });
    const { w } = v;
    await v.press(w.set.backOf("Somebody Else"));
    await v.sees(w.studio.back("Somebody Else"));
    await waitFor(() =>
      expect(screen.queryByRole("button", { name: w.set.backOf("Somebody Else") })).toBeNull(),
    );
    expect(await s.count(`from g.things where id = '${id}' and not gone`)).toBe(1);
    await v.hand.selectOptions(screen.getByLabelText(w.set.patience), "5");
    await v.sees(w.studio.saved(""));
    await v.settled();
    expect(await s.count("from g.settings where what = 'patience' and value = '5'")).toBe(1);
    v.close();
    const e = visit(s.server, { lang, as: PEOPLE.editor, path: "/next/settings" });
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/?$/));
    e.close();
  });
});
