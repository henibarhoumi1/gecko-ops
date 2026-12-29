import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
HTMLMediaElement.prototype.pause = () => {};
HTMLMediaElement.prototype.load = () => {};

const MB = 1024 * 1024;
const NAME = "نصف وجه، ١٤ يوم";
const file = (name: string, size: number, type = "video/mp4") =>
  new File([new Uint8Array(size)], name, { type, lastModified: 1 });
const drop = (at: Element, ...files: File[]) => fireEvent.drop(at, { dataTransfer: { files } });

describe.each(LANGS)("files, in %s", (lang) => {
  it(
    "go up while the signal comes and goes, and down once the balance is in",
    { timeout: 60_000 },
    async () => {
      const s = await stage("full");
      await s.server.db.query(
        "insert into g.money (month_id, dir, label, amount, opens) values ($1, 'in', 'balance', 1499, 'files')",
        [s.month],
      );
      let g = visit(s.server, {
        lang,
        as: PEOPLE.founder,
        path: `/next/months/${s.month}`,
        // The signal goes with the second part in the air.
        wire: (real) => ({
          part: async (going, n, piece, sent) => {
            if (n === 2 && !cut++) g.device.signal(false);
            return real.part(going, n, piece, sent);
          },
        }),
      });
      let cut = 0;
      const { w } = g;
      const f = w.files;
      await g.press(new RegExp(`^${w.review.add.reel}$`));
      const win = await g.window(NAME);
      const at = win.querySelector(".cut-new .drop-in")!;
      drop(at, file("a.pdf", 10, "application/pdf"));
      await g.sees(w.cut.onlyVideo);
      drop(at, file("V01.mp4", 20 * MB));
      await g.press(w.cut.send, win);
      await g.sees(f.waiting);
      await g.sees(f.sent(f.size(8 * MB), f.size(20 * MB)));
      g.device.signal(true);
      await within(win).findByText(/^(The client has it|Le client l’a)/);
      expect(screen.queryByRole("region", { name: f.going })).toBeNull();
      await g.settled();
      g.close();

      let v = visit(s.server, { lang, as: PEOPLE.client });
      const row = () => screen.findByRole("button", { name: new RegExp(NAME) });
      await v.hand.click(await row());
      await v.press(w.cut.yes);
      await v.settled();
      v.close();

      // The clean files: named by themselves, with the caption and the words of the cover.
      g = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/post" });
      const space = await screen.findByText(f.space(f.size(20 * MB), f.size(10240 * MB)));
      expect(space).toBeInTheDocument();
      await g.hand.click(await row());
      const over = await g.window(NAME);
      const [clean, cover] = await waitFor(() => {
        const all = over.querySelectorAll(".cut-new .drop-in");
        expect(all).toHaveLength(2);
        return [...all];
      });
      await g.press(w.cut.handOver, over);
      await g.sees(w.no.needs_content);
      drop(clean!, file("export 9x16.MP4", 9 * MB), file("cut 2.mov", 2 * MB, "video/quicktime"));
      drop(cover!, file("x.gif", 10, "image/gif"));
      await g.sees(f.bad);
      drop(cover!, file("x.png", 10, "image/png"));
      const names = within(over).getAllByLabelText(f.name) as HTMLInputElement[];
      const first = `Maison Lumière, ${NAME}.mp4`;
      expect(names.map((x) => x.value)).toEqual([first, `Maison Lumière, ${NAME} 2.mov`]);
      await g.hand.clear(names[1]!);
      await g.hand.type(names[1]!, "Sans texte.mov");
      const caption = within(over).getByLabelText(f.caption);
      await g.hand.clear(caption);
      await g.hand.type(caption, "Une lumière douce");
      await g.hand.type(within(over).getByLabelText(f.cover), "14 jours");
      await g.press(w.cut.handOver, over);
      await g.sees(w.cut.handed);
      await g.settled();
      g.close();

      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.hand.click(await row());
      await v.sees(w.cut.balance);
      expect(document.body.textContent).not.toContain("Sans texte");
      expect(document.body.textContent).not.toContain("Une lumière douce");
      v.close();
      await s.server.db.query("update g.money set paid_on = current_date where opens = 'files'");
      v = visit(s.server, { lang, as: PEOPLE.client });
      await v.hand.click(await row());
      const kept: string[] = [];
      const click = vi.spyOn(HTMLAnchorElement.prototype, "click").mockImplementation(function (
        this: HTMLAnchorElement,
      ) {
        kept.push(this.download);
      });
      await v.press(f.downloadIt(first));
      await v.press(f.downloadIt("Sans texte.mov"));
      await waitFor(() => expect(kept).toEqual([first, "Sans texte.mov"]));
      click.mockRestore();
      await v.sees("Une lumière douce");
      await v.sees("14 jours");
      v.close();

      // Something was missing: it is handed over again, and what was there stays.
      g = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/post" });
      await g.hand.click(await row());
      const more = await g.window(NAME);
      await g.press(f.again, more);
      drop(more.querySelector(".cut-new .drop-in")!, file("c.mp4", MB));
      await g.press(f.remove("Sans texte.mov"), more);
      await g.press(w.cut.handOver, more);
      await within(more).findByText(`Maison Lumière, ${NAME} 3.mp4`);
      expect(more.textContent).not.toContain("Sans texte");
      await g.settled();
      expect(await s.count("from g.versions where what = 'final'")).toBe(2);
    },
  );

  it("stop when somebody says so, and say when there is no room", async () => {
    const s = await stage("full");
    const g = visit(s.server, {
      lang,
      as: PEOPLE.founder,
      path: `/next/months/${s.month}`,
      wire: () => ({ part: () => new Promise(() => {}) }),
    });
    const { w } = g;
    await g.press(new RegExp(`^${w.review.add.reel}$`));
    const win = await g.window(NAME);
    drop(win.querySelector(".cut-new .drop-in")!, file("V01.mp4", MB));
    await g.press(w.cut.send, win);
    await g.press(w.files.stop);
    await g.sees(w.files.stopped);
    await s.server.db.query("insert into g.settings (what, value) values ('room_r2_gb', '0')");
    drop(win.querySelector(".cut-new .drop-in")!, file("V02.mp4", MB));
    await g.press(w.cut.send, win);
    await g.sees(w.no.no_room);
  });
});
