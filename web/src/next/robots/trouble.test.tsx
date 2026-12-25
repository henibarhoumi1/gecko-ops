import { screen } from "@testing-library/react";
import { LANGS, PEOPLE, cleanDevice, stage, visit } from "./kit";

beforeEach(cleanDevice);

describe.each(LANGS)("when something breaks, in %s", (lang) => {
  it("the page says so, the rest stands, and the founder can read what happened", async () => {
    const s = await stage("full");
    const quiet = vi.spyOn(console, "error").mockImplementation(() => {});
    // An answer nobody expected.
    let broken = true;
    let v = visit(s.server, {
      lang,
      as: PEOPLE.editor,
      path: `/next/months/${s.month}`,
      wire: (real) => ({
        call: async <T,>(door: Parameters<typeof real.call>[0], args?: Record<string, unknown>) => {
          const x = await real.call<Record<string, unknown>>(door, args);
          return (door === "next_month" && broken ? { ...x, reels: [null] } : x) as T;
        },
      }),
    });
    await v.title(v.w.states.brokeTitle);
    expect(screen.getByRole("link", { name: v.w.months.title })).toBeInTheDocument();
    broken = false;
    await v.store.refresh();
    await v.press(v.w.states.again);
    await v.sees("Three minutes");
    await v.settled();
    quiet.mockRestore();
    v.close();

    v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.press(v.w.nav.you);
    await v.press(new RegExp(v.w.me.broke));
    const box = await v.window(v.w.problems.title);
    expect(box).toHaveTextContent("TypeError");
    expect(box).toHaveTextContent("Sami");
    expect(box).toHaveTextContent(`/next/months/${s.month}`);
    // Never what was typed.
    expect(box).not.toHaveTextContent("Three minutes");
  });

  it("nothing broke", async () => {
    const s = await stage("empty");
    const v = visit(s.server, { lang, as: PEOPLE.founder });
    await v.press(v.w.nav.you);
    await v.press(v.w.me.broke);
    await v.sees(v.w.problems.empty);
  });
});
