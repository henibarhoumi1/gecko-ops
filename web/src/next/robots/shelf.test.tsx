// What stands around a month: a reference that plays, an idea from the client, the papers, and an invitation to help.
import { fireEvent, render, screen, waitFor, within } from "@testing-library/react";
import { goesTo, linkFrom, linksIn, plays } from "../base/plays";
import { Text } from "../base/Text";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => (cleanDevice(), localStorage.clear()));
const IG = "https://www.instagram.com/reel/DTUzz1sjdbv/?igsh=abc";
const PLAYER = "https://www.instagram.com/p/DTUzz1sjdbv/embed/";

it("a link becomes a player, and nothing typed goes into a frame", () => {
  const src = (u: string) => plays(u)?.src;
  expect(src(IG)).toBe(PLAYER);
  expect(src("https://instagram.com/some.body/reels/DTUzz1sjdbv")).toBe(PLAYER);
  expect(src("https://www.tiktok.com/@a.b/video/7312345678901234567?x=1")).toContain(
    "/v1/7312345678901234567",
  );
  expect(src("https://youtu.be/dQw4w9WgXcQ?t=3")).toContain("/embed/dQw4w9WgXcQ?");
  expect(plays("https://www.youtube.com/shorts/dQw4w9WgXcQ")?.wide).toBe(false);
  expect(plays("https://www.youtube.com/watch?v=dQw4w9WgXcQ")?.wide).toBe(true);
  expect(plays("https://x.test/a.mp4")?.how).toBe("video");
  for (const no of [
    "javascript:alert(1)",
    "https://instagram.com.evil.test/reel/DTUzz1sjdbv/",
    "https://www.instagram.com/some.body/",
    "https://www.cosmos.so/e/1",
    "no",
  ])
    expect(plays(no), no).toBeNull();
  expect(linksIn("References: https://a.test/x, (https://b.test/y).")).toEqual([
    "https://a.test/x",
    "https://b.test/y",
  ]);
  expect(linkFrom("instagram.com/reel/abcdef")).toBe("https://instagram.com/reel/abcdef");
  expect(linkFrom("Look https://a.test/x wow")).toBe("https://a.test/x");
  expect(linkFrom("a nice one")).toBeNull();
  expect(goesTo(IG)).toBe("instagram.com");
});
it("a page is drawn, and never run", () => {
  render(
    <Text>
      {
        "# Big\nSome **bold** and [a link](https://a.test/x) and [a bad one](javascript:alert(1))\n- [x] done\n- [ ] not yet\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n<img src=x onerror=alert(1)>"
      }
    </Text>,
  );
  screen.getByRole("heading", { level: 1, name: "Big" });
  expect(screen.getAllByRole("link").map((a) => a.getAttribute("href"))).toEqual([
    "https://a.test/x",
  ]);
  expect(screen.getAllByRole("listitem")).toHaveLength(2);
  screen.getByRole("cell", { name: "2" });
  expect(document.querySelector("img")).toBeNull();
});

describe.each(LANGS)("around a month, in %s", (lang) => {
  it("references and ideas, from both sides", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    const at = `/next/months/${s.month}`;
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: at });
    const t = v.w.shelf;
    await v.hand.click(await screen.findByRole("tab", { name: t.tab }));
    const [link] = await screen.findAllByLabelText(t.link);
    await v.hand.type(link!, "not a link");
    await v.hand.click(screen.getAllByRole("button", { name: t.add })[0]!);
    await v.sees(t.notLink);
    await v.hand.clear(link!);
    await v.hand.type(link!, IG);
    await v.hand.click(screen.getAllByRole("button", { name: t.add })[0]!);
    expect(await screen.findByTitle(t.playerOf("instagram.com"))).toHaveAttribute("src", PLAYER);
    expect(await s.count("from g.refs where reel_id is not null and not shown")).toBe(1);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.client, path: `/next/months/${s.month}/brand` });
    await v.title(t.yours);
    expect(screen.queryByText(t.play)).toBeNull();
    await v.hand.type(screen.getByLabelText(t.idea), "The oven at six");
    await v.hand.type(screen.getByLabelText(t.yourLink), "youtu.be/dQw4w9WgXcQ");
    await v.press(t.send);
    await v.sees("The oven at six");
    await v.sees(t.sent);
    await v.press(new RegExp(t.play));
    screen.getByTitle(t.playerOf("youtu.be"));
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/" });
    await v.hand.click(await screen.findByText(v.w.today.ideas(1)));
    await v.sees("The oven at six");
    await v.press(t.got);
    await waitFor(() => expect(screen.queryByText(t.fresh)).toBeNull());
  });

  it("papers: written, kept, shown, taken away", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    const at = `/next/months/${s.month}`;
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: at });
    const t = v.w.shelf;
    await v.hand.click(await screen.findByRole("tab", { name: v.w.write.tabs.month }));
    await v.press(t.strategyGo);
    fireEvent.change(await screen.findByLabelText(t.body), {
      target: { value: "## Who\nThe whole street" },
    });
    v.close(); // closed before it was saved
    const id = location.pathname.split("/").pop()!;
    v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/docs/${id}?write` });
    expect(await screen.findByLabelText(t.body)).toHaveValue("## Who\nThe whole street");
    await v.press(t.save);
    await v.title("Who");
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/docs" });
    await v.sees(t.strategyTitle("Maison Lumière"));
    await v.press(t.new);
    const box = await v.window(t.new);
    await v.hand.click(within(box).getByRole("radio", { name: "Maison Lumière" }));
    await v.hand.click(within(box).getByRole("radio", { name: t.kind.file }));
    const file = new File(["%PDF"], "Proposition é.pdf", { type: "application/pdf" });
    await v.hand.upload(box.querySelector<HTMLInputElement>("input[type=file]")!, file);
    await v.hand.click(within(box).getByRole("radio", { name: t.may.client }));
    await v.press(t.keep, box);
    await v.sees("Proposition é");
    await v.sees("PDF");
    expect(
      await s.count("from g.papers where kind = 'file' and file ~ '/file.pdf$' and who = 'client'"),
    ).toBe(1);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.client, path: `/next/months/${s.month}/brand` });
    await v.title(t.shared);
    await v.sees("Proposition é");
    expect(screen.queryByText(t.strategyTitle("Maison Lumière"))).toBeNull();
    const tab = { location: { href: "" }, opener: {}, close() {} };
    const opened = vi.spyOn(window, "open").mockReturnValue(tab as unknown as Window);
    await v.press("Proposition é");
    await waitFor(() => expect(tab.location.href).toMatch(/^(blob:|\/gecko)/));
    opened.mockRestore();
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/docs" });
    await v.press(`${t.settings}, Proposition é`);
    await v.press(t.remove, await v.window(t.settings));
    await waitFor(() => expect(screen.queryByText("Proposition é")).toBeNull());
    await v.press(v.w.done.undo);
    await v.sees("Proposition é");
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.editor, path: "/next/docs" });
    await waitFor(() => expect(location.pathname).not.toContain("docs"));
    expect(screen.queryByText(t.title)).toBeNull();
  });

  it("an invitation to help with the day", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}?answers` });
    const t = v.w.shelf;
    await v.press(t.helpGo);
    const box = await v.window(t.help);
    await v.press(t.helpShow, box);
    within(box).getByText(t.helpNeeds);
    await v.hand.type(within(box).getByLabelText(t.helpAmount), "400");
    await v.press(t.helpShow, box);
    await v.sees(new RegExp(t.seen));
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.client });
    await v.title(t.help);
    await v.sees(t.helpText);
    await v.sees(t.helpFree);
    screen.getByText(/^400/);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}?answers` });
    await v.press(`${t.edit}, ${t.help}`);
    await v.press(t.remove, await v.window(t.help));
    await v.sees(t.helpNone);
  });
});
