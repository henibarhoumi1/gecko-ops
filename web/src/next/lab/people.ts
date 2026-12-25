// Made-up people and a made-up brand. Nobody here is a client of Gecko.
import { fingerprint, newSecret } from "../data/secret";
import type { LabServer } from "./server";

export const PEOPLE = {
  founder: "00000000-0000-4000-8000-000000000001",
  producer: "00000000-0000-4000-8000-000000000002",
  editor: "00000000-0000-4000-8000-000000000003",
  client: "00000000-0000-4000-8000-000000000004",
  stranger: "00000000-0000-4000-8000-000000000005",
} as const;

const id = () => crypto.randomUUID();

/** The logins, and the founder's place in the live app. Nobody has opened the studio yet. */
export async function newStudio(s: LabServer): Promise<void> {
  for (const u of Object.values(PEOPLE)) await s.login(u);
  await s.db.query("insert into public.workspace_members (user_id, role) values ($1, 'founder')", [
    PEOPLE.founder,
  ]);
}

export interface Doing {
  press(
    who: string,
    what: string,
    on: string,
    data?: object,
    seen?: string | null,
  ): Promise<unknown>;
  brand(name: string, month: string): Promise<{ brand: string; month: string }>;
  month(brand: string, month: string): Promise<string>;
  invite(brand: string, name: string, more?: object): Promise<{ person: string; secret: string }>;
  reel(
    month: string,
    lines: [kind: string, text: string][],
    kind?: string,
    pos?: string,
  ): Promise<string>;
  send(reel: string, scope?: "idea" | "all"): Promise<void>;
}

/** The same doors the screens use, for setting a stage. */
export function doing(s: LabServer): Doing {
  const F = PEOPLE.founder;
  const press: Doing["press"] = (who, what, on, data = {}, seen = null) =>
    s.call(who, "next_press", { p_id: id(), p_what: what, p_on: on, p_seen: seen, p_data: data });
  return {
    press,
    async brand(name, month) {
      const at = { brand: id(), month: id() };
      await press(F, "month", at.month, { brand: at.brand, brand_name: name, name: month });
      return at;
    },
    async month(brand, name) {
      const at = id();
      await press(F, "month", at, { brand, name });
      return at;
    },
    async invite(brand, name, more = {}) {
      const secret = newSecret();
      const person = id();
      const hash = await fingerprint(secret);
      await press(F, "invite", brand, { person, name, invite: id(), hash, ...more });
      return { person, secret };
    },
    async reel(month, lines, kind = "reel", pos = "m") {
      const reel = id();
      const ops = lines.map(([k, text], i) => ({
        line: id(),
        reel,
        kind: k,
        text,
        pos: `m${String(i).padStart(3, "0")}`,
      }));
      await s.call(F, "next_type", { p_id: id(), p_ops: [{ reel, month, kind, pos }, ...ops] });
      return reel;
    },
    async send(reel, scope = "all") {
      const { rows } = await s.db.query<{ m: string }>("select g.mark(g.page($1, $2)) m", [
        reel,
        scope,
      ]);
      await press(F, "send", reel, { scope }, rows[0]!.m);
    },
  };
}

/** Everybody signed in once, and a brand with nothing in its month. */
export async function emptyMonth(s: LabServer) {
  const d = doing(s);
  await s.call(PEOPLE.founder, "next_begin", { p_name: "Heni" });
  const at = await d.brand("Maison Lumière", "2027-01");
  const { person, secret } = await d.invite(at.brand, "Yasmine");
  // Yasmine opened her link on another day, with her own login.
  await s.db.query("update g.people set user_id = $1 where id = $2", [PEOPLE.client, person]);
  await s.db.query("update g.invites set opened_at = now(), opener = $1 where person_id = $2", [
    "0".repeat(64),
    person,
  ]);
  for (const [who, name, role] of [
    [PEOPLE.producer, "Nadia", "producer"],
    [PEOPLE.editor, "Sami", "editor"],
  ]) {
    const { rows } = await s.db.query<{ id: string }>(
      "insert into g.people (user_id, name, side, role) values ($1, $2, 'gecko', $3) returning id",
      [who, name, role],
    );
    await s.db.query("insert into g.seats (person_id, brand_id) values ($1, $2)", [
      rows[0]!.id,
      at.brand,
    ]);
  }
  return { ...at, person, secret, doing: d };
}

/** A month in the middle of its life, so every situation is on the page: Arabic, French, a long name, no name. */
export async function fullMonth(s: LabServer, month: string) {
  const d = doing(s);
  const C = PEOPLE.client;
  const F = PEOPLE.founder;
  const two = (title: string, idea: string): [string, string][] => [
    ["title", title],
    ["idea", idea],
    ["hook", "Quatre."],
    ["say", "On a vidé le pot sur la table."],
  ];
  const r: Record<string, string> = {};
  r.agreed = await d.reel(
    month,
    two("Three minutes", "Her whole evening routine in one take."),
    "reel",
    "a",
  );
  await d.send(r.agreed);
  await d.press(C, "yes", r.agreed, {}, "1");
  r.cut = await d.reel(
    month,
    two("نصف وجه، ١٤ يوم", "She uses the cream on one side of her face only."),
    "reel",
    "b",
  );
  await d.send(r.cut);
  await d.press(C, "yes", r.cut, {}, "1");
  await d.press(F, "filmed", r.cut);
  r.back = await d.reel(
    month,
    two("L’étagère de ma mère", "Onze crèmes, un pot vide."),
    "reel",
    "c",
  );
  await d.send(r.back);
  const note = { id: id(), kind: "note", text: "Can it be my own mother’s hand?" };
  await d.press(C, "answer", r.back, { items: [note], if_done: true }, "1");
  r.sent = await d.reel(
    month,
    two("Four things", "We empty the jar on a table and name what’s inside."),
    "reel",
    "d",
  );
  await d.send(r.sent);
  r.arabic = await d.reel(
    month,
    two("عندي ثلاثة دقايق والتاي على النار", "The kettle is the clock."),
    "reel",
    "e",
  );
  await d.send(r.arabic, "idea");
  r.script = await d.reel(
    month,
    two("Le cadeau qu’elle garde", "Un pour elle, un pour moi."),
    "reel",
    "f",
  );
  await d.send(r.script, "idea");
  await d.press(C, "yes", r.script, {}, "1");
  const long =
    "The six in the morning bathroom, no light, no filter and no make-up, before anybody else in the house wakes up";
  r.long = await d.reel(month, two(long, "The real morning."), "reel", "g");
  r.carousel = await d.reel(
    month,
    [
      ["title", "Quatre ingrédients"],
      ["idea", "One slide each."],
      ["slide", "De l’huile d’olive"],
    ],
    "carousel",
    "h",
  );
  r.photos = await d.reel(
    month,
    [
      ["title", "The jar, by the window"],
      ["idea", "Morning light."],
    ],
    "photos",
    "i",
  );
  r.untitled = await d.reel(month, [["idea", "She reads the old label out loud."]], "reel", "j");
  const day = new Date(Date.now() + 12 * 86_400_000).toISOString().slice(0, 10);
  await d.press(F, "shoot", month, {
    day,
    at: "09:30",
    place: "Maison Lumière, La Marsa",
    ready: ["Eleven old jars, empty", "The table by the window, cleared", "كيسان التاي متاع الدار"],
  });
  return r;
}
