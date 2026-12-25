import type { Home, Month, Shoot } from "./types";
import type { Parcel } from "./shelf";
import type { Op } from "./typist";
import { pressed, typed } from "./reels";

/** What a press looks like before the server has answered: shown at once, on top of the last copy. */
type Press = { p_id: string; p_what: string; p_on: string; p_data: Record<string, unknown> };
const presses = (waiting: readonly Parcel[]) =>
  waiting
    .filter((p) => p.door === "next_press")
    .map((p) => ({ ...(p.args as unknown as Press), at: p.at }));

export function overHome(home: Home, waiting: readonly Parcel[]): Home {
  let { brands, months } = home;
  for (const p of presses(waiting)) {
    if (p.p_what === "month" && !months.some((m) => m.id === p.p_on)) {
      const brand = String(p.p_data.brand);
      if (!brands.some((b) => b.id === brand))
        brands = [...brands, { id: brand, name: String(p.p_data.brand_name), n: 0 }];
      months = [{ id: p.p_on, brand, name: String(p.p_data.name), reels: [] }, ...months];
    }
    // Undo names the press it takes back. The month came with it, so it goes with it.
    if (p.p_what === "undo") {
      const gone = p.p_data.month as string | undefined;
      const brand = p.p_data.new_brand as string | undefined;
      if (gone) months = months.filter((m) => m.id !== gone);
      if (brand) brands = brands.filter((b) => b.id !== brand);
    }
  }
  return { ...home, brands, months };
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
    if (!row || !brand || !list.some((p) => p.p_what === "month" && p.p_on === id))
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
  let { people, log, shoot } = m;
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
  return { ...m, people, log, shoot, reels };
}
