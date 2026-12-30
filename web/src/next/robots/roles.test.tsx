// Everybody tries to see what isn't theirs: every page by its address, and every door behind them.
import { screen, waitFor } from "@testing-library/react";
import { here, plus } from "../day/day";
import type { Door } from "../data/wire";
import { LANGS, PEOPLE, aWhile, cleanDevice, stage, visit, type Stage } from "./kit";

beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const F = PEOPLE.founder;
const id = () => crypto.randomUUID();

/** A studio with a little of everything somebody could be curious about. */
async function busy() {
  const s = await stage("full");
  const day = id();
  await s.doing.press(F, "day", day, { title: "One morning", day: plus(here(), 5) });
  await s.doing.press(F, "month_price", s.month, { price: 7777, deposit: 7000 });
  await s.doing.press(F, "item", id(), {
    ...{ kind: "person", name: "Lina Secret", phone: "+000 909", price: 6666, per: "day" },
  });
  await s.doing.press(F, "item", id(), {
    ...{ kind: "line", dir: "out", label: "Rent of the office", amount: 5555, day: here() },
  });
  return { ...s, day };
}
const UUID = /[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/g;
const PRIVATE = /7.?777|7.?000|777|6.?666|5.?555|Lina Secret|Rent of the office/;

type Who = keyof typeof PEOPLE | "nobody";
const doorsOf = (s: Stage & { day: string }): [Door, object, Who[]][] => {
  const both: Who[] = ["founder", "producer"];
  const team: Who[] = [...both, "editor"];
  const list = (p_what: string, who: Who[]): [Door, object, Who[]] => [
    "next_list",
    { p_what },
    who,
  ];
  return [
    ["next_calendar", { p_from: here(), p_to: plus(here(), 9) }, team],
    ["next_board", {}, team],
    list("tasks", team),
    ["next_past", { p_reel: s.reels.agreed }, team],
    ["next_leads", {}, both],
    ["next_papers", {}, both],
    ["next_day", { p_day: s.day }, both],
    ["next_web", {}, both],
    ["next_aside", {}, both],
    ["next_space", {}, both],
    ["next_as", { p_person: s.person, p_door: "next_home", p_id: null }, both],
    ...["money", "book", "brands", "results", `brand ${s.brand}`].map((x) => list(x, both)),
    ["next_problems", {}, ["founder"]],
    ["next_moving", {}, ["founder"]],
    ["next_old", {}, ["founder"]],
    ["next_old_pages", {}, ["founder"]],
    ["next_deliveries", {}, ["founder"]],
    ["next_month", { p_month: s.month }, [...team, "client"]],
  ];
};

it("every door opens for whom it should, and for nobody else", { timeout: 60_000 }, async () => {
  const s = await busy();
  for (const [door, args, may] of doorsOf(s))
    for (const who of [...(Object.keys(PEOPLE) as Who[]), "nobody"] as Who[]) {
      const said = await s.server
        .call(who === "nobody" ? null : PEOPLE[who], door as never, args as never)
        .then(
          () => "open",
          () => "shut",
        );
      expect(`${door} ${JSON.stringify(args)} ${who}: ${said}`).toBe(
        `${door} ${JSON.stringify(args)} ${who}: ${may.includes(who) ? "open" : "shut"}`,
      );
    }
});

it("what an editor and a client are given has no price and no address book in it", async () => {
  const s = await busy();
  const read = async (who: string, door: Door, args: object) =>
    // An id is drawn by chance, and may hold any figure.
    JSON.stringify(await s.server.call(who, door as never, args as never)).replace(UUID, "");
  for (const [door, args] of [
    ["next_home", {}],
    ["next_month", { p_month: s.month }],
    ["next_board", {}],
    ["next_calendar", { p_from: here(), p_to: plus(here(), 9) }],
    ["next_list", { p_what: "tasks" }],
  ] as [Door, object][])
    expect(await read(PEOPLE.editor, door, args), door).not.toMatch(PRIVATE);
  // The client who pays reads the price of her own project, and nothing of what it costs Gecko.
  const hers = await read(PEOPLE.client, "next_month", { p_month: s.month });
  expect(hers).toContain("7000");
  expect(hers).not.toMatch(/6.?666|5.?555|Lina Secret|Rent of the office/);
});

const pages = (s: Stage & { day: string }) => [
  ...["leads", "sell", "docs", "brands", `brands/${s.brand}`, `brands/${s.brand}/finance`],
  ...["shoots", `shoots/${s.day}`, "book/models", "book/crew", "results", `results/${s.month}`],
  ...["finance", "finance?see=moves", "settings", "moving", "deliveries"],
];
describe.each(LANGS)("a curious address, in %s", (lang) => {
  it("shows an editor and a client nothing that isn't theirs", { timeout: 90_000 }, async () => {
    const s = await busy();
    for (const who of ["editor", "client"] as const)
      for (const page of pages(s)) {
        const v = visit(s.server, { lang, as: PEOPLE[who], path: `/next/${page}` });
        await screen.findAllByRole("main");
        await waitFor(() => expect(screen.queryByRole("status", { name: /./ })).toBeNull());
        await aWhile(30);
        const text = document.body.textContent!;
        expect(text, `${who} at ${page}`).not.toMatch(
          who === "editor" ? PRIVATE : /6.?666|5.?555|Lina Secret|Rent of the office/,
        );
        v.close();
      }
  });
  it("keeps the producer out of the founder's own pages", { timeout: 60_000 }, async () => {
    const s = await busy();
    for (const page of ["deliveries", "moving"]) {
      const v = visit(s.server, { lang, as: PEOPLE.producer, path: `/next/${page}` });
      await waitFor(() => expect(location.pathname).toMatch(/^\/next\/?$/));
      v.close();
    }
  });
});
