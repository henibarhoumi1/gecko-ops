import { screen, waitFor } from "@testing-library/react";
import { Refused } from "../data/wire";
import { newSecret } from "../data/secret";
import { LANGS, PEOPLE, aWhile, cleanDevice, path, stage, visit } from "./kit";

beforeEach(cleanDevice);

describe.each(LANGS)("the way in, in %s", (lang) => {
  const open = (secret: string) => `/next/open?l=${lang}#${secret}`;

  it("the founder: an email, a link, a name, and an empty studio", async () => {
    const s = await stage("first");
    let v = visit(s.server, { lang });
    await v.title(v.w.signIn.title);
    await v.press(v.w.signIn.send);
    await v.sees(v.w.signIn.needsEmail);
    const email = screen.getByLabelText(new RegExp(v.w.signIn.email));
    await v.hand.type(email, "nobody@example.com");
    await v.press(v.w.signIn.send);
    await v.sees(v.w.no.email_unknown);
    await v.hand.clear(email);
    await v.hand.type(email, "founder@example.com{Enter}");
    await v.title(v.w.signIn.sentTitle);
    await v.sees(v.w.signIn.sent("founder@example.com"));

    v.device.be(PEOPLE.founder); // the link in the email
    await v.title(v.w.begin.title);
    await v.press(v.w.begin.go);
    await v.sees(v.w.no.needs_words);
    await v.hand.type(screen.getByLabelText(new RegExp(v.w.begin.name)), "Heni{Enter}");
    await v.title(/Heni/); // the day, with one thing to do
    await v.hand.click(
      await screen.findByRole("link", { name: new RegExp(v.w.months.emptyTitle) }),
    );
    await v.title(v.w.months.emptyTitle);
    expect(await s.count("from g.people where role = 'founder' and name = 'Heni'")).toBe(1);

    v.close();
    v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.title(v.w.months.emptyTitle);
  });

  it("a login that has no place here says so", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.stranger });
    await v.title(v.w.nobody.title);
    await v.press(v.w.me.out);
    await v.title(v.w.signIn.title);
  });

  it("a client: one link, one press, an empty month, and still there tomorrow", async () => {
    const s = await stage("empty");
    const { secret, person } = await s.doing.invite(s.brand, "Leïla");
    let v = visit(s.server, { lang: lang === "fr" ? "en" : "fr", path: open(secret) });
    // The page comes in the language of the message.
    const w = (await import("../words")).WORDS[lang];
    await v.title(w.open.title);
    await aWhile();
    // Looking at the link uses nothing: WhatsApp looks too.
    expect(
      await s.count("from g.invites where opened_at is not null and person_id = $1", [person]),
    ).toBe(0);
    await v.press(w.open.go);
    await v.title(/Janvier|January/);
    await v.sees(w.client.empty);
    expect(path()).toBe("/next");
    const user = await v.device.wire.who();
    expect(await s.count("from g.people where id = $1 and user_id = $2", [person, user])).toBe(1);

    v.close();
    v = visit(s.server, { lang, as: user });
    await v.sees(w.client.empty);

    // Her old link again, on the same phone: it knows her.
    v.close();
    v = visit(s.server, { lang, as: user, path: open(secret) });
    await v.title(w.open.already("Leïla"));
    await v.press(w.open.stay);
    await v.sees(w.client.empty);
  });

  it.each(["link_used", "link_old", "link_replaced", "link_unknown", "cut"] as const)(
    "a link that opens nothing says why: %s",
    async (why) => {
      const s = await stage("empty");
      const { secret, person } = await s.doing.invite(s.brand, "Leïla");
      if (why === "link_used") await s.server.openLink(secret, "another phone");
      if (why === "link_old")
        await s.server.db.query("update g.invites set until = now() - interval '1 minute'");
      if (why === "link_replaced")
        await s.doing.press(PEOPLE.founder, "link", person, {
          invite: crypto.randomUUID(),
          hash: "f".repeat(64),
        });
      const at =
        why === "link_unknown" ? newSecret() : why === "cut" ? secret.slice(0, 20) : secret;
      const v = visit(s.server, { lang, path: open(at) });
      if (why !== "cut") await v.press(v.w.open.go);
      const said = why === "cut" ? "link_unknown" : why;
      await v.title(v.w.open.wrong[said]);
      await v.sees(new RegExp(v.w.open.wrongLead[said].slice(0, 30)));
      expect(await v.device.wire.who()).toBeNull();
    },
  );

  it("somebody already signed in chooses: stay, or come in as the person of the link", async () => {
    const s = await stage("empty");
    const { secret } = await s.doing.invite(s.brand, "Leïla");
    let v = visit(s.server, { lang, as: PEOPLE.founder, path: open(secret) });
    await v.title(v.w.open.already("Heni"));
    await v.press(v.w.open.stay);
    await v.title(/Heni/);
    expect(await s.count("from g.invites where opened_at is not null and until > now()")).toBe(1); // only Yasmine's

    v.close();
    v = visit(s.server, { lang, as: PEOPLE.founder, path: open(secret) });
    await v.press(v.w.open.anyway);
    await v.sees(v.w.client.empty);
    expect(screen.queryByText(v.w.months.new)).toBeNull();
  });

  it("the answer got lost on the way: the same press again lets her in", async () => {
    const s = await stage("empty");
    const { secret } = await s.doing.invite(s.brand, "Leïla");
    const v = visit(s.server, { lang, path: open(secret) });
    v.device.lose(1);
    await v.press(v.w.open.go);
    await v.sees(v.w.no.offline);
    await v.press(v.w.open.go);
    await v.sees(v.w.client.empty);
    expect(await s.count("from g.events where what = 'opened'")).toBe(1);
  });

  it("a database that isn't ready says so, and nothing is spent", async () => {
    const s = await stage("empty");
    const { secret } = await s.doing.invite(s.brand, "Leïla");
    const notReady = async () => Promise.reject(new Refused("not_ready"));
    let v = visit(s.server, { lang, path: open(secret), wire: () => ({ openLink: notReady }) });
    await v.press(v.w.open.go);
    await v.sees(v.w.open.notYet);
    v.close();
    v = visit(s.server, { lang, as: PEOPLE.founder, wire: () => ({ call: notReady }) });
    await v.title(v.w.states.notReadyTitle);
  });

  it("no signal on the first visit: it waits, and opens by itself", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    v.device.signal(false);
    await v.title(v.w.states.offlineTitle);
    v.device.signal(true);
    await v.title(v.w.months.title);
  });

  it("signing out forgets what was on the screen", async () => {
    const s = await stage("empty");
    let v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.press(v.w.nav.you);
    await v.press(v.w.me.out);
    await v.title(v.w.signIn.title);
    v.close();
    v = visit(s.server, { lang, as: PEOPLE.founder });
    v.device.signal(false);
    await v.title(v.w.states.offlineTitle); // no copy left behind
    expect(screen.queryByText(/Maison Lumière/)).toBeNull();
  });

  it("a client is asked before signing out, because there is no password", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.client });
    await v.press(v.w.nav.you);
    await v.press(v.w.me.out);
    let box = await v.window(v.w.me.outClientTitle);
    await v.press(v.w.open.stay, box);
    await v.sees(v.w.client.empty);
    await v.press(v.w.nav.you);
    await v.press(v.w.me.out);
    box = await v.window(v.w.me.outClientTitle);
    await v.press(v.w.me.out, box);
    await v.title(v.w.signIn.title);
  });
});

it("the language changes everywhere at once, and stays", async () => {
  const s = await stage("empty");
  const v = visit(s.server, { lang: "en", as: PEOPLE.founder });
  await v.title("Projects");
  await v.press("You and your settings");
  await v.press("Français");
  await v.title("Projets");
  expect(document.documentElement.lang).toBe("fr");
  expect(localStorage.getItem("gecko.lang")).toBe("fr");
  await waitFor(() => expect(document.title).toBe("Projets · Gecko"));
});
