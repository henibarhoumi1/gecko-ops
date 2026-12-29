import type { Home, Month, Offer, Shoot } from "./types";
import type { Parcel } from "./shelf";
import type { Op } from "./typist";
import { pressed, typed } from "./reels";
import { dayPresses, overDays } from "../shoot/day";
import { overAsks, overBook } from "../studio/things";

/** What a press looks like before the server has answered: shown at once, on top of the last copy. */
type Press = { p_id: string; p_what: string; p_on: string; p_data: Record<string, unknown> };
const presses = (waiting: readonly Parcel[]) =>
  waiting
    .filter((p) => p.door === "next_press")
    .map((p) => ({ ...(p.args as unknown as Press), at: p.at }));

export function overHome(home: Home, waiting: readonly Parcel[]): Home {
  let { brands, months, offers } = home;
  for (const p of presses(waiting)) {
    if (p.p_what === "month" && !months.some((m) => m.id === p.p_on)) {
      const brand = String(p.p_data.brand);
      if (!brands.some((b) => b.id === brand))
        brands = [...brands, { id: brand, name: String(p.p_data.brand_name), n: 0 }];
      months = [{ id: p.p_on, brand, name: String(p.p_data.name), reels: [] }, ...months];
    }
    offers = offered(offers, p);
    if (p.p_what === "offer" && !brands.some((b) => b.id === p.p_data.brand))
      brands = [...brands, { id: String(p.p_data.brand), name: String(p.p_data.brand_name), n: 0 }];
    const paid = p.p_what === "offer_paid" && offers?.find((o) => o.id === p.p_on);
    if (paid && !months.some((m) => m.id === p.p_data.month)) {
      const [id, name] = [String(p.p_data.month), String(p.p_data.name)];
      months = [{ id, brand: paid.brand, name, reels: [] }, ...months];
    }
    // Undo names the press it takes back. The month came with it, so it goes with it.
    if (p.p_what === "undo") {
      const gone = p.p_data.month as string | undefined;
      const brand = p.p_data.new_brand as string | undefined;
      if (gone) months = months.filter((m) => m.id !== gone);
      if (brand) brands = brands.filter((b) => b.id !== brand);
    }
  }
  const book = home.book && overBook(home.book, waiting);
  const asks = home.asks && overAsks(home.asks, waiting, home.me?.name ?? "");
  const now = {
    ...home,
    ...{ brands, months },
    ...(offers && { offers }),
    ...(book && { book }),
    ...(asks && { asks }),
  };
  return home.days ? { ...now, days: overDays(home.days, now, dayPresses(waiting)) } : now;
}

type Pressed = ReturnType<typeof presses>[number];
/** The proposals, with what was just pressed on them. */
function offered(offers: Offer[] | undefined, { p_what, p_on, p_data: d, at }: Pressed) {
  if (!offers) return offers;
  const now = new Date(at).toISOString();
  const change = (id: unknown, to: Partial<Offer>) =>
    offers.map((o) => (o.id === id ? { ...o, ...to } : o));
  if (p_what === "offer" && !offers.some((o) => o.id === p_on)) {
    const { brand, brand_name: name, code, title, lang, price, deposit, pay } = d;
    const nothing = { seen: 0, seen_at: null, yes_at: null, contact: null, paid_at: null };
    const said = { brand, name, code, title, lang, price, deposit, pay } as Partial<Offer>;
    return [
      { id: p_on, at: now, ...said, ...nothing, month: null, closed: false } as Offer,
      ...offers,
    ];
  }
  if (p_what === "offer_shut" || p_what === "offer_open")
    return change(p_on, { closed: p_what === "offer_shut" });
  if (p_what === "offer_paid") return change(p_on, { paid_at: now, month: String(d.month) });
  if (p_what === "undo" && d.unpaid) return change(d.unpaid, { paid_at: null, month: null });
  if (p_what === "undo" && d.offer) return offers.filter((o) => o.id !== d.offer);
  return offers;
}

export function overMonth(
  month: Month | undefined,
  home: Home,
  id: string,
  waiting: readonly Parcel[],
  typing: readonly Op[] = [],
): Month | undefined {
  const list = presses(waiting);
  let m = month;
  if (!m) {
    // Opened a second ago and not sent yet: it is empty, and that is true.
    const row = home.months.find((x) => x.id === id);
    const brand = row && home.brands.find((b) => b.id === row.brand);
    if (
      !row ||
      !brand ||
      !list.some(
        (p) => (p.p_what === "month" ? p.p_on : p.p_what === "offer_paid" && p.p_data.month) === id,
      )
    )
      return undefined;
    // A brand the server knows may have people already. This device can't say who, so it says nothing.
    const people = brand.n > 0 ? null : [];
    m = {
      id,
      name: row.name,
      brand,
      n: 0,
      reels: [],
      more: 0,
      people,
      log: [],
      hooks: 2,
      may: true,
    };
  }
  let { people, log, shoot, money } = m;
  for (const p of list) {
    const d = p.p_data;
    const line = (what: string, name: unknown) => {
      if (!log || log.some((l) => l.id === p.p_id)) return;
      const at = new Date(p.at).toISOString();
      const who = home.me?.name ?? "";
      log = [
        { id: p.p_id, at, what, who, me: true, name: String(name ?? ""), undone: false },
        ...log,
      ];
    };
    if (p.p_what === "month" && p.p_on === id) line("month", d.name);
    if (p.p_what === "invite" && p.p_on === m.brand.id) {
      if (people && !people.some((x) => x.id === d.person))
        people = [
          ...people,
          {
            id: String(d.person),
            name: String(d.name),
            decides: d.decides !== false,
            money: d.money !== false,
            in: false,
            link: { until: "" },
          },
        ].sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
      line("invite", d.name);
    }
    const linked = p.p_what === "link" && people?.find((x) => x.id === p.p_on);
    if (linked) {
      line("link", linked.name);
      people = people!.map((x) => (x === linked ? { ...x, link: { until: "" } } : x));
    }
    if (p.p_what === "paid" || p.p_what === "unpaid") {
      const paid_on = p.p_what === "paid" ? new Date(p.at).toLocaleDateString("en-CA") : null;
      money = money?.map((x) => (x.id === p.p_on ? { ...x, paid_on } : x));
    }
    if (p.p_what === "shoot" && p.p_on === id) {
      line("shoot", "");
      shoot = d.day ? (d as unknown as Shoot) : null;
    }
    if (p.p_what === "undo") {
      // The day as it was comes with the undo: the server puts back the same one.
      if ("shoot" in d) shoot = d.shoot as Shoot | null;
      log = log?.map((l) => (l.id === p.p_on ? { ...l, undone: true } : l)) ?? null;
      if (d.person) people = people?.filter((x) => x.id !== d.person) ?? null;
    }
  }
  const side = home.me?.side ?? "client";
  let { reels } = m;
  for (const p of waiting) {
    if (p.door === "next_type") reels = typed(reels, id, p.args.p_ops as Op[]);
    if (p.door === "next_press") reels = pressed(reels, p.args as unknown as Press, side);
  }
  if (typing.length) reels = typed(reels, id, typing);
  const asks = m.asks && overAsks(m.asks, waiting, home.me?.name ?? "");
  return { ...m, people, log, shoot, money, reels, ...(asks && { asks }) };
}
