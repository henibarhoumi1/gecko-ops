import { screen, waitFor, within } from "@testing-library/react";
import { dayName } from "../words";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(cleanDevice);
const secretIn = (text: string) => /#([A-Za-z0-9_-]{43})(\s|$)/.exec(text)![1]!;

describe.each(LANGS)("inviting a client, in %s", (lang) => {
  it("makes a link that opens, writes the message, and keeps no trace of the secret", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    const w = v.w;
    await v.press(w.invite.go);
    let box = await v.window(w.invite.title);
    await v.press(w.invite.make, box);
    await v.sees(w.invite.needsName);
    await v.hand.type(within(box).getByLabelText(new RegExp(w.invite.name)), "Leïla");
    await v.hand.click(within(box).getByLabelText(w.invite.money));
    await v.hand.click(within(box).getByRole("radio", { name: w.lang[lang] }));
    await v.press(w.invite.make, box);

    box = await v.window(w.invite.readyTitle("Leïla"));
    const message = (await within(box).findByLabelText(w.invite.message)) as HTMLTextAreaElement;
    expect(message.value).toContain(lang === "fr" ? "Bonjour Leïla" : "Hello Leïla");
    expect(message.value).toContain(`/next/open?l=${lang}#`);
    const secret = secretIn(message.value);
    await v.hand.type(message, "\nHeni");
    await v.press(w.invite.copy, box);
    await within(box).findByRole("button", { name: w.invite.copied });
    expect(await navigator.clipboard.readText()).toBe(message.value);
    const wa = within(box).getByRole("link", { name: w.invite.whatsapp }) as HTMLAnchorElement;
    expect(new URL(wa.href).searchParams.get("text")).toBe(message.value);
    await v.press(w.done.close, box);

    // Two weeks, her rights as ticked, and she stands in the list and in the log.
    const until = new Date(Date.now() + 14 * 86_400_000);
    await v.sees(new RegExp(w.person.link(dayName(until.getTime(), lang))));
    await v.sees(new RegExp(w.person.noMoney));
    await v.sees(w.log.invite(w.log.you, "Leïla"));
    expect(
      await s.count(
        "from g.seats s join g.people p on p.id = s.person_id where p.name = 'Leïla' and s.decides and not s.money",
      ),
    ).toBe(1);
    const { rows } = await s.server.db.query("select * from g.invites, g.writes, g.events");
    expect(JSON.stringify(rows)).not.toContain(secret);

    // It opens, and the founder's page says so by itself.
    await s.server.openLink(secret, "her phone");
    await v.sees(w.person.in + "");
    await v.sees(w.log.opened("Leïla"));
  });

  it("a new link stops the old one", async () => {
    const s = await stage("empty");
    const old = await s.doing.invite(s.brand, "Leïla");
    const v = visit(s.server, { lang, as: PEOPLE.producer, path: `/next/months/${s.month}` });
    const w = v.w;
    await v.press(w.person.newLinkFor("Leïla"));
    const box = await v.window(w.person.newLinkFor("Leïla"));
    await v.press(w.invite.make, box);
    const message = (await screen.findByLabelText(w.invite.message)) as HTMLTextAreaElement;
    await expect(s.server.openLink(old.secret, "a phone")).rejects.toThrow("link_replaced");
    await s.server.openLink(secretIn(message.value), "a phone");
    expect(await s.count("from g.people where name = 'Leïla'")).toBe(1);
  });

  it("taken back: the person goes, and the link opens nothing", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    const w = v.w;
    await v.press(w.invite.go);
    const box = await v.window(w.invite.title);
    await v.hand.type(within(box).getByLabelText(new RegExp(w.invite.name)), "Leïla");
    await v.press(w.invite.make, box);
    const message = (await screen.findByLabelText(w.invite.message)) as HTMLTextAreaElement;
    const secret = secretIn(message.value);
    await v.press(w.done.undo, await v.window(w.invite.readyTitle("Leïla")));
    await v.sees(w.done.undone);
    await v.settled();
    const people = screen.getByRole("heading", { name: w.month.people }).closest("section")!;
    await waitFor(() => expect(people).not.toHaveTextContent("Leïla"));
    await expect(s.server.openLink(secret, "a phone")).rejects.toThrow("link_replaced");
  });

  it("without signal: the link waits, and says so, until the server has it", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder, path: `/next/months/${s.month}` });
    const w = v.w;
    await v.press(w.invite.go);
    const box = await v.window(w.invite.title);
    v.device.signal(false);
    await v.hand.type(within(box).getByLabelText(new RegExp(w.invite.name)), "Leïla{Enter}");
    await v.sees(w.invite.waiting);
    expect(screen.queryByLabelText(w.invite.message)).toBeNull();
    await v.sees(w.person.waiting);
    v.device.signal(true);
    expect(await screen.findByLabelText(w.invite.message)).toBeInTheDocument();
  });
});
