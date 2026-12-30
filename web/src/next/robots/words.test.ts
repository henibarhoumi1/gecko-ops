import { WORDS, inviteMessage, monthName, nextMonths, when } from "../words";

/** Every sentence of a language, with the made-up ones filled in. */
function all(x: unknown, at = ""): [string, string][] {
  if (typeof x === "string") return [[at, x]];
  if (typeof x === "function")
    return [1, 2].flatMap((n) => [
      [`${at}(${n})`, String((x as (...a: unknown[]) => string)(n, n))],
    ]) as [string, string][];
  return Object.entries(x as object).flatMap(([k, v]) => all(v, at ? `${at}.${k}` : k));
}

describe.each(["en", "fr"] as const)("the words in %s", (lang) => {
  const words = all(WORDS[lang]);
  it("are all there", () => {
    expect(words.length).toBeGreaterThan(150);
    for (const [at, text] of words) expect(text.trim(), at).not.toBe("");
  });
  it("have no dashes, no dots in threes and no shouting", () => {
    for (const [at, text] of words) expect(text, at).not.toMatch(/[—–]|\.\.\.|…|!/);
  });
});
it("French is French: nothing was left in English", () => {
  const en = new Map(all(WORDS.en));
  const same = all(WORDS.fr).filter(([at, text]) => en.get(at) === text && /[a-z]{4,}/i.test(text));
  expect(same.map(([at]) => at).filter((at) => !SAME.includes(at.replace(/\(.*/, "")))).toEqual([]);
});
// The same word in both languages.
const SAME = [
  "space.part.post",
  "nav.pages",
  "months.reels",
  "reel.kind.reel",
  "app",
  "lang.en",
  "lang.fr",
  "invite.namePlace",
  "invite.message",
  "leads.stage.won",
  "claude.open",
  "shelf.title",
  "shelf.papers",
  "shelf.kind.text",
  "shelf.kind.claude",
  "shelf.may.gecko",
  "paper.all",
  "results.sheet.reels",
  "set.roles.4.0",
  "brands.title",
  "space.menu",
  "space.part.production",
  "space.part.documents",
  "box.brands",
];

describe("days and months", () => {
  const now = new Date(2026, 11, 25, 15, 0);
  it("a month has its name, with its year when it could be another one", () => {
    expect(monthName("2026-12", "en", false, now)).toBe("December");
    expect(monthName("2027-01", "en", false, now)).toBe("January");
    expect(monthName("2027-02", "fr", false, now)).toBe("Février");
    expect(monthName("2027-02", "fr", true, now)).toBe("février");
    expect(monthName("2025-12", "en", false, now)).toBe("December 2025");
    expect(monthName("2027-12", "fr", true, now)).toBe("décembre 2027");
    expect(monthName("Ramadan", "fr", false, now)).toBe("Ramadan");
  });
  it("the next months cross the year", () => {
    expect(nextMonths(3, now)).toEqual(["2026-12", "2027-01", "2027-02"]);
    expect(nextMonths(2, new Date(2027, 0, 31))).toEqual(["2027-01", "2027-02"]);
  });
  it("a moment sits inside a sentence", () => {
    expect(when(new Date(2026, 11, 25, 9, 5).getTime(), "en", now)).toBe("at 09:05");
    expect(when(new Date(2026, 11, 24, 23, 59).getTime(), "fr", now)).toBe("hier à 23:59");
    expect(when(new Date(2026, 11, 3, 18, 20).getTime(), "en", now)).toBe("on 3 December at 18:20");
  });
});
it("the message carries the link on its own line, so WhatsApp makes it one", () => {
  for (const lang of ["en", "fr"] as const)
    expect(inviteMessage(lang, "Leïla", "https://x/y#z").split("\n")).toEqual([
      expect.stringContaining("Leïla"),
      "https://x/y#z",
    ]);
});
