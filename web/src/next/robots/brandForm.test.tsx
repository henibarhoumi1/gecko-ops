// The questions inside a month: Gecko asks, the client answers on a bad signal, Gecko reads.
import { screen, waitFor, within } from "@testing-library/react";
import { asked } from "../offer/questions";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(() => (cleanDevice(), localStorage.clear()));

describe.each(LANGS)("the questions in a month, in %s", (lang) => {
  it("asked, answered, read", { timeout: 60_000 }, async () => {
    const s = await stage("full");
    const at = `/next/months/${s.month}`;
    const all = asked("kitchen").length;

    // Nobody asked: her month has no questions.
    let v = visit(s.server, { lang, as: PEOPLE.client });
    const f = v.w.form;
    await v.title(v.w.client.waitingTitle(2));
    expect(screen.queryByText(f.tell("Maison Lumière"))).toBeNull();
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder, path: at });
    await v.hand.click(await screen.findByRole("tab", { name: v.w.write.tabs.month }));
    await v.press(f.askGo);
    const box = await v.window(f.askTitle);
    await v.hand.click(within(box).getByRole("radio", { name: f.askKind.kitchen }));
    within(box).getByText(f.askCount(all));
    await v.press(f.askSend, box);
    await v.sees(f.askWait);
    // Taken back, and asked again.
    await v.press(f.askBack);
    await v.press(f.askGo);
    await v.press(f.askSend, await v.window(f.askTitle));
    await v.sees(f.askWait);
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.client });
    await v.title(f.tell("Maison Lumière"));
    await v.sees(f.tellCard(all));
    await v.press(f.stepGo);
    await v.hand.type(await screen.findByLabelText(f.ask.baker), "Leïla");
    await waitFor(async () =>
      expect(await s.count("from g.forms where data->>'baker' = 'Leïla'")).toBe(1),
    );
    v.device.signal(false);
    await v.press(f.pick.collab!.yes!);
    await waitFor(() => expect(screen.getByRole("status")).toHaveTextContent(f.waiting));
    v.close(); // closed with an answer that never left

    v = visit(s.server, { lang, as: PEOPLE.client });
    await v.sees(f.count(2, all));
    await v.press(f.tellOn);
    expect(await screen.findByLabelText(f.ask.baker)).toHaveValue("Leïla");
    expect(screen.getByRole("button", { name: f.pick.collab!.yes! })).toHaveAttribute(
      "aria-pressed",
      "true",
    );
    await v.press(f.send);
    await v.sees(f.sent);
    await v.press(f.tellBack);
    await v.hand.click(await screen.findByRole("link", { name: v.w.yours.brand }));
    await v.press(f.tellSee);
    expect(await screen.findByLabelText(f.ask.baker)).toHaveValue("Leïla");
    v.close();
    expect(await s.count("from g.events where what = 'brand_form'")).toBe(1);

    v = visit(s.server, { lang, as: PEOPLE.founder, path: "/next/" });
    await v.hand.click(await screen.findByText(v.w.today.told("Maison Lumière")));
    const win = await v.window(f.readOf("Maison Lumière"));
    within(win).getByText("Leïla");
    within(win).getByText(f.pick.collab!.yes!);
    within(win).getByText(new RegExp(f.so(2, all)));
    v.close();

    // An editor cuts. The questions are not theirs.
    v = visit(s.server, { lang, as: PEOPLE.editor, path: at });
    await v.reel("Three minutes");
    expect(screen.queryByText(f.askTitle)).toBeNull();
    expect(v.store.home()?.forms).toBeUndefined();
  });
});
