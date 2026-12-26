import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { here } from "../day/day";
import { colOf, type Card } from "../day/board";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
HTMLMediaElement.prototype.pause = () => {};
HTMLMediaElement.prototype.load = () => {};
const NAME = "نصف وجه، ١٤ يوم";
const mp4 = (name: string) => new File(["video"], name, { type: "video/mp4" });

describe("where a video stands", () => {
  const at = (x: Partial<Card>) =>
    colOf({
      ...{ step: "edit", stand: "making", started: null, try: null, final: false },
      ...x,
    } as Card);
  const tried = (back: string | null) => ({ try: { back } as Card["try"] });
  it("is read off what happened to it", () => {
    expect(at({})).toBe("todo");
    expect(at({ started: "x" })).toBe("doing");
    expect(at(tried(null))).toBe("check");
    expect(at(tried("Shorter"))).toBe("doing");
    expect(at({ stand: "sent" })).toBe("client");
    expect(at({ stand: "change" })).toBe("change");
    expect(at({ stand: "change", ...tried(null) })).toBe("check");
    expect(at({ step: "ready" })).toBe("ready");
    expect(at({ step: "ready", final: true })).toBe("done");
    expect(at({ step: "live" })).toBe("done");
  });
});

describe.each(LANGS)("post-production, in %s", (lang) => {
  it("goes to an editor, back to Gecko, and then to the client", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    const column = (name: string) => screen.findByRole("region", { name });
    const opened = async (v: ReturnType<typeof visit>, col: string) => {
      await v.hand.click(await within(await column(col)).findByRole("button", { name: /نصف وجه/ }));
      return v.window(NAME);
    };
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/post" });
    const { w } = v;
    const p = w.post;
    let win = await opened(v, p.cols.todo);
    const sami = (await within(win).findAllByRole("option", { name: "Sami" }))[0]!;
    await v.hand.selectOptions(within(win).getByLabelText(p.who), sami);
    await waitFor(() =>
      expect(within(win).getByLabelText<HTMLSelectElement>(p.who).value).not.toBe(""),
    );
    fireEvent.change(within(win).getByLabelText(p.due), { target: { value: here() } });
    fireEvent.blur(within(win).getByLabelText(p.due));
    await waitFor(async () =>
      expect(await s.count(`from g.reels where cut_due = '${here()}'`)).toBe(1),
    );
    v.close();

    // The editor has it on their first page, starts, and shows it. The client is nowhere near.
    v = visit(s.server, { lang, as: PEOPLE.editor, path: "/next/" });
    await v.hand.click(await screen.findByRole("link", { name: /نصف وجه/ }));
    win = await v.window(NAME);
    await v.press(p.start, win);
    await waitFor(async () =>
      expect(await s.count("from g.reels where cut_on is not null")).toBe(1),
    );
    expect(within(win).queryByRole("button", { name: w.cut.send })).toBeNull();
    await v.hand.upload(
      within(win).getByLabelText(w.cut.choose, { selector: "input" }),
      mp4("a.mp4"),
    );
    await v.press(p.look, win);
    await v.sees(p.shown);
    await v.sees(p.waits);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/" });
    await v.hand.click(await screen.findByRole("link", { name: new RegExp(p.toCheck(1)) }));
    win = await opened(v, p.cols.check);
    await v.press(p.notYet, win);
    await v.hand.type(within(win).getByLabelText(p.why), "Shorter start");
    await v.press(p.tell, win);
    await v.sees(p.back("Shorter start"));
    expect(await s.count("from g.versions where what = 'cut' and given")).toBe(0);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.editor, path: "/next/post" });
    win = await opened(v, p.cols.doing);
    await v.hand.upload(
      within(win).getByLabelText(w.cut.choose, { selector: "input" }),
      mp4("b.mp4"),
    );
    await v.press(p.look, win);
    await v.sees(p.isTry(2));
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/post" });
    win = await opened(v, p.cols.check);
    await v.press(p.good, win);
    await within(await column(p.cols.client)).findByRole("button", { name: /نصف وجه/ });
    expect(await s.count("from g.versions where what = 'cut' and given and v = 1")).toBe(1);
  });
});
