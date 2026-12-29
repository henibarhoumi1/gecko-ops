import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
HTMLMediaElement.prototype.pause = () => {};
HTMLMediaElement.prototype.load = () => {};
HTMLMediaElement.prototype.play = () => Promise.resolve();

const mp4 = (name: string) => new File([name], name, { type: "video/mp4" });
const png = (name: string) => new File([name], name, { type: "image/png" });

describe.each(LANGS)("a review, in %s", (lang) => {
  const as = (server: Parameters<typeof visit>[0], who: string, path?: string) =>
    visit(server, { lang, as: who, path });

  it("takes a video for a reel whose script nobody has read", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    const v = as(s.server, PEOPLE.founder, `/next/months/${s.month}`);
    const { w } = v;
    const r = w.review;
    const NAME = "The jar, by the window";
    // The last reel of the month is an idea with no name; the one before is a photo set nobody has seen.
    const more = await screen.findAllByRole("button", { name: w.write.more });
    await v.hand.click(more.at(-2)!);
    await v.hand.click(await screen.findByRole("menuitem", { name: new RegExp(r.already.photos) }));
    let win = await v.window(NAME);
    await v.sees(r.none.photos);
    await v.hand.upload(within(win).getByLabelText(r.chooseSet, { selector: "input" }), [
      png("10.png"),
      png("2.png"),
    ]);
    // In the order of their names, and then in ours.
    await v.press(r.later(1), win);
    await v.press(w.cut.send, win);
    await within(win).findByText(/^(The client has it|Le client l’a)/);
    await v.settled();
    expect(
      await s.count(
        "from g.versions where what = 'cut' and given and content->'files'->0->>'name' = '10.png'",
      ),
    ).toBe(1);
    v.close();

    const c = as(s.server, PEOPLE.client);
    await c.hand.click(await screen.findByRole("button", { name: new RegExp(NAME) }));
    await c.sees(r.of(1, 2));
    await c.press(r.after);
    await c.press(w.cut.change);
    await c.sees(r.onPicture(r.picture("photos", 2)));
    await c.hand.type(screen.getByLabelText(w.cut.what), "Too dark");
    await c.press(w.cut.add1);
    await c.press(w.cut.sendMine(1));
    await c.settled();
    c.close();

    const g = as(s.server, PEOPLE.founder, "/next/post");
    await g.hand.click(await screen.findByRole("button", { name: new RegExp(NAME) }));
    win = await g.window(NAME);
    await within(win).findByRole("button", { name: w.cut.goTo(r.picture("photos", 2)) });
    await g.press(w.write.did, win);
    // Only the second picture changes. The first stays where it was.
    await g.hand.click(await within(win).findByRole("button", { name: r.swap(2) }));
    await g.hand.upload(win.querySelector<HTMLInputElement>(".cut-new > input")!, png("2 b.png"));
    await g.press(w.cut.send, win);
    await within(win).findByText(new RegExp(w.cut.version(2)));
    await g.settled();
    expect(
      await s.count(
        "from g.versions where v = 2 and what = 'cut' and content->'files'->0->>'name' = '10.png' and content->'files'->1->>'name' = '2 b.png'",
      ),
    ).toBe(1);
    await g.press(r.beside, win);
    expect(within(win).getByLabelText<HTMLSelectElement>(r.left).value).toBe("1");
    expect(within(win).getByLabelText<HTMLSelectElement>(r.right).value).toBe("2");
    await within(win).findByText("Too dark");
  });

  it("starts from a video without a script, with two hooks", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    let v = as(s.server, PEOPLE.founder, "/next/post");
    const { w } = v;
    const r = w.review;
    const drop = (at: HTMLElement, n: number, f: File) =>
      fireEvent.drop(at.querySelectorAll(".cut-new .drop-in")[n]!, {
        dataTransfer: { files: [f] },
      });
    await v.press(r.fresh);
    let win = await v.window(r.fresh);
    await v.press(r.go, win);
    await v.sees(r.needsName);
    await v.hand.type(within(win).getByLabelText(r.name), "Kitchen, before and after");
    await v.press(r.go, win);
    win = await v.window("Kitchen, before and after");
    await waitFor(() => expect(win.querySelector(".cut-new .drop-in")).not.toBeNull());
    drop(win, 0, mp4("a.mp4"));
    await v.press(r.second, win);
    drop(win, 1, mp4("b.mp4"));
    await v.press(w.cut.send, win);
    await within(win).findByText(/^(The client has it|Le client l’a)/);
    await v.settled();
    v.close();

    // The client never saw a word of it. They get its name, and both hooks.
    v = as(s.server, PEOPLE.client);
    await v.hand.click(await screen.findByRole("button", { name: /Kitchen/ }));
    await v.title("Kitchen, before and after");
    await v.press(r.hook.b);
    await waitFor(() => expect(document.querySelector("video")).not.toBeNull());
    document.querySelector("video")!.currentTime = 4;
    await v.press(w.cut.change);
    await v.sees(w.cut.onSpot(r.at("0:04", "b")));
    await v.hand.type(screen.getByLabelText(w.cut.what), "Start on the sink");
    await v.press(w.cut.add1);
    await v.press(w.cut.sendMine(1));
    await v.settled();
    v.close();

    v = as(s.server, PEOPLE.founder, "/next/post");
    await v.hand.click(await screen.findByRole("button", { name: /Kitchen/ }));
    win = await v.window("Kitchen, before and after");
    await within(win).findByRole("button", { name: w.cut.goTo(r.at("0:04", "b")) });
    drop(win, 1, mp4("b2.mp4"));
    await v.press(w.cut.send, win);
    await within(win).findByText(new RegExp(w.cut.version(2)));
    await v.settled();
    // Hook A is the file it was, hook B is another.
    expect(
      await s.count(
        "from g.versions x join g.versions y using (reel_id, what) where x.v = 1 and y.v = 2 and what = 'cut' and x.content->>'file' = y.content->>'file' and x.content->'b'->>'file' <> y.content->'b'->>'file'",
      ),
    ).toBe(1);
    await v.press(r.beside, win);
    await v.press(r.playBoth, win);
    await v.press(r.stopBoth, win);
  });

  it("puts a script back where it was, one press later", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    const v = as(s.server, PEOPLE.founder, "/next/post");
    const { w } = v;
    await v.press(w.review.fresh);
    const win = await v.window(w.review.fresh);
    await waitFor(() => expect(within(win).getAllByRole("option").length).toBeGreaterThan(8));
    await v.hand.selectOptions(within(win).getByLabelText(w.review.which), "Four things");
    await v.press(w.review.go, win);
    await v.window("Four things");
    expect(await s.count("from g.reels where id = $1 and step = 'edit'", [s.reels.sent])).toBe(1);
    v.close();
  });
});
