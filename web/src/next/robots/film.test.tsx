import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { oldCampaign } from "../lab/people";
import { LANGS, PEOPLE, cleanDevice, stage, visit, type Stage } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
// jsdom has a video tag and can't play it. The second it stands on is all these pages ask of it.
HTMLMediaElement.prototype.pause = () => {};
HTMLMediaElement.prototype.load = () => {};

const mp4 = (name = "V01.mp4") => new File(["video"], name, { type: "video/mp4" });
const videoOf = (at: HTMLElement) => at.querySelector("video")!;
const NAME = "نصف وجه، ١٤ يوم";
const month = (s: Stage) => `/next/months/${s.month}`;

describe.each(LANGS)("a video, in %s", (lang) => {
  it(
    "goes there and back until the yes, and its files wait for the balance",
    {
      timeout: 60_000,
    },
    async () => {
      const s = await stage("full");
      await s.server.db.query(
        "insert into g.money (month_id, dir, label, amount, opens) values ($1, 'in', 'balance', 1499, 'files')",
        [s.month],
      );
      let g = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
      const { w } = g;
      const c = w.cut;
      const mine = async (v: typeof g) =>
        await screen
          .findAllByRole("button", {
            name: new RegExp(
              `^(${[w.review.add.reel, w.review.open.reel, c.give, c.toDo(2)].join("|")})$`,
            ),
          })
          .then((all) => (v.hand.click(all.at(-1)!), v.window(NAME)));
      let win = await mine(g);
      await g.sees(w.review.none.reel);
      const drop = (at: HTMLElement, f: File) =>
        fireEvent.drop(at.querySelector(".cut-new .drop-in")!, { dataTransfer: { files: [f] } });
      drop(win, new File(["x"], "a.png", { type: "image/png" }));
      await g.sees(c.onlyVideo);
      drop(win, mp4());
      await g.press(c.send, win);
      await within(win).findByText(/^(The client has it|Le client l’a)/);
      expect(videoOf(win)).not.toBeNull();
      await g.settled();
      g.close();

      // The client stops it, says two things, and closes the page before sending. They are still there.
      let v = visit(s.server, { lang, as: PEOPLE.client });
      const row = () => screen.findByRole("button", { name: new RegExp(NAME) });
      await v.hand.click(await row());
      await v.title(NAME);
      const film = () => videoOf(document.body);
      await waitFor(() => expect(film()).not.toBeNull());
      film().currentTime = 7.25;
      await v.press(c.change);
      await v.sees(c.onSpot("0:07"));
      await v.hand.type(screen.getByLabelText(c.what), "Plus lent ici");
      await v.press(c.add1);
      await v.press(c.another);
      await v.press(c.notASpot);
      await v.hand.type(screen.getByLabelText(c.what), "The logo is small");
      await v.press(c.add1);
      v.close();
      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.hand.click(await row());
      await v.sees("Plus lent ici");
      await v.press(c.sendMine(2));
      await v.settled();
      v.close();

      g = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
      win = await mine(g);
      await g.sees(c.asked(2));
      within(win).getByRole("button", { name: c.goTo("0:07") });
      for (let i = 0; i < 2; i++)
        await g.hand.click(within(win).getAllByRole("button", { name: w.write.did })[0]!);
      await g.sees(c.allDone);
      drop(win, mp4("V01 b.mp4"));
      await g.hand.type(within(win).getByLabelText(c.changed), "Slower");
      await g.press(c.send, win);
      await within(win).findByText(/^(The client has it|Le client l’a)/);
      expect(win.textContent).toContain(c.version(2));
      await g.settled();
      g.close();

      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.hand.click(await row());
      await v.sees("Slower");
      await v.press(c.yes);
      await v.settled();
      v.close();
      expect(await s.count("from g.reels where step = 'ready'")).toBe(1);

      g = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
      win = await mine(g);
      await g.hand.type(within(win).getByLabelText(w.files.link), "drive");
      await g.press(c.handOver, win);
      await g.sees(c.badLink);
      await g.hand.clear(within(win).getByLabelText(w.files.link));
      await g.hand.type(within(win).getByLabelText(w.files.link), "https://drive.test/a");
      await g.press(c.handOver, win);
      await g.sees(c.handed);
      await g.settled();
      g.close();

      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.hand.click(await row());
      await v.sees(c.balance);
      expect(screen.queryByRole("link", { name: c.openFiles })).toBeNull();
      v.close();

      g = visit(s.server, { lang, as: PEOPLE.founder, path: month(s) });
      await g.hand.click(await screen.findByRole("tab", { name: w.write.tabs.month }));
      await g.press(w.money.arrived);
      await g.settled();
      g.close();
      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.hand.click(await row());
      expect(await screen.findByRole("link", { name: c.openFiles })).toHaveAttribute(
        "href",
        "https://drive.test/a",
      );
      await v.press(c.posted);
      await v.settled();
      expect(await s.count("from g.reels where step = 'live'")).toBe(1);
    },
  );

  it("a campaign comes over from the old app, with its videos on their scripts", async () => {
    const s = await stage("empty");
    await oldCampaign(s.server);
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    const { w } = v;
    await v.press(w.bring.open);
    const win = await v.window(w.bring.title);
    await v.sees(w.bring.what(1, 2, 2, 1));
    await v.hand.selectOptions(within(win).getByLabelText("V01"), "One bowl, one breath");
    await v.press(w.bring.go, win);
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/months\//));
    await v.sees(w.bring.brought("Winter"));
    await v.settled();
    const page = await v.page();
    for (const line of ["title: One bowl, one breath", "hook: Breathe in.", "title: V02"])
      expect(page).toContain(line);
    expect(await s.count("from g.versions where what = 'cut' and given")).toBe(2);
    expect(
      await s.count("from g.reels r join g.months m on m.id = r.month_id where m.name = 'Winter'"),
    ).toBe(4);
    v.close();
    const again = visit(s.server, { lang, as: PEOPLE.founder });
    await again.press(w.bring.open);
    await again.sees(w.bring.none);
  });

  it("a video that came alone finds its script later", async () => {
    const s = await stage("empty");
    await oldCampaign(s.server);
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    const { w } = v;
    await v.press(w.bring.open);
    await v.press(w.bring.go, await v.window(w.bring.title));
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/months\//));
    await v.settled();
    await s.server.db.query(
      "update g.reels r set step = 'edit' from g.lines l where l.reel_id = r.id and l.text = 'One bowl, one breath'",
    );
    v.close();
    const again = visit(s.server, { lang, as: PEOPLE.founder, path: location.pathname });
    const open = await screen.findAllByRole("button", { name: new RegExp(w.review.open.reel) });
    await again.hand.click(open[0]!);
    const win = await again.window("V01");
    await again.hand.selectOptions(
      within(win).getByLabelText(w.join.which),
      "One bowl, one breath",
    );
    await again.press(w.join.go, win);
    await again.sees(w.join.done);
    await waitFor(async () => expect(await again.page()).not.toContain("title: V01"));
    expect(
      await s.count(
        "from g.versions v join g.lines l on l.reel_id = v.reel_id and l.kind = 'title' where v.what = 'cut' and l.text = 'One bowl, one breath'",
      ),
    ).toBe(1);
  });
});
