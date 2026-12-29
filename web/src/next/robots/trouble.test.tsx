import { screen } from "@testing-library/react";
import { got } from "../base/part";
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
    await v.press(v.w.states.again);
    await v.reel("Three minutes");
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

it("a page whose file went with an old version opens the app again, once", async () => {
  sessionStorage.clear();
  const open = vi.fn();
  const gone = () => Promise.reject(new TypeError("Failed to fetch dynamically imported module"));
  void got(gone, open);
  await vi.waitFor(() => expect(open).toHaveBeenCalledOnce());
  // A second time in a minute it isn't the version: the page says what happened.
  await expect(got(gone, open)).rejects.toThrow("Failed to fetch");
  expect(open).toHaveBeenCalledOnce();
  await expect(got(() => Promise.resolve(1), open)).resolves.toBe(1);
  sessionStorage.clear();
});
