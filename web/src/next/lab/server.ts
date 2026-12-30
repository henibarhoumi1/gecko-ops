// The whole back end in one page: a real PostgreSQL (PGlite), the real migrations, and the few things around them. The robots
// run the real screens against it, and so does the try-it mode of a preview.
import { PGlite } from "@electric-sql/pglite";
import rules from "../../../../supabase/migrations/202612260001_next_rules.sql?raw";
import foundation from "../../../../supabase/migrations/202612260002_next_foundation.sql?raw";
import writing from "../../../../supabase/migrations/202612260003_next_writing.sql?raw";
import client from "../../../../supabase/migrations/202612260004_next_client.sql?raw";
import offers from "../../../../supabase/migrations/202612260005_next_offers.sql?raw";
import cuts from "../../../../supabase/migrations/202612260006_next_cuts.sql?raw";
import bring from "../../../../supabase/migrations/202612260007_next_bring.sql?raw";
import leads from "../../../../supabase/migrations/202612260008_next_leads.sql?raw";
import today from "../../../../supabase/migrations/202612260009_next_today.sql?raw";
import post from "../../../../supabase/migrations/202612260010_next_post.sql?raw";
import form from "../../../../supabase/migrations/202612260011_next_form.sql?raw";
import brandForm from "../../../../supabase/migrations/202612260012_next_brand_form.sql?raw";
import shelf from "../../../../supabase/migrations/202612260013_next_shelf.sql?raw";
import look from "../../../../supabase/migrations/202612260014_next_look.sql?raw";
import delivery from "../../../../supabase/migrations/202612290001_next_delivery.sql?raw";
import filesSql from "../../../../supabase/migrations/202612290012_next_files.sql?raw";
import reviewSql from "../../../../supabase/migrations/202612290013_next_review.sql?raw";
import daysSql from "../../../../supabase/migrations/202612290014_next_days.sql?raw";
import bookSql from "../../../../supabase/migrations/202612290015_next_book.sql?raw";
import moneySql from "../../../../supabase/migrations/202612290016_next_money.sql?raw";
import studioSql from "../../../../supabase/migrations/202612290017_next_studio.sql?raw";
import resultsSql from "../../../../supabase/migrations/202612290018_next_results.sql?raw";
import movingSql from "../../../../supabase/migrations/202612290019_next_moving.sql?raw";
import settingsSql from "../../../../supabase/migrations/202612290020_next_settings.sql?raw";
import tunisSql from "../../../../supabase/migrations/202612300001_next_tunis_day.sql?raw";
import privateSql from "../../../../supabase/migrations/202612300002_next_private_films.sql?raw";
import visitsSql from "../../../../supabase/migrations/202612300003_next_visits.sql?raw";
import base from "./base.sql?raw";
import { fingerprint } from "../data/secret";
import { Refused, reason } from "../data/wire";

const CAST: Record<string, string> = {
  p_id: "uuid",
  p_on: "uuid",
  p_month: "uuid",
  p_reel: "uuid",
  p_lead: "uuid",
  p_day: "uuid",
  p_from: "date",
  p_to: "date",
  p_user: "uuid",
  p_visit: "uuid",
  p_person: "uuid",
  p_data: "jsonb",
  p_args: "jsonb",
  p_ops: "jsonb",
  p_n: "bigint",
  p_done: "boolean",
  p_put: "boolean",
  p_take: "boolean",
};

type Role = "authenticated" | "service_role";
type Args = Record<string, unknown>;

export class LabServer {
  #line = new Set<{ topic: string; tell: (n: number) => void }>();
  #all = new Set<(topic: string, n: number) => void>();
  private constructor(readonly db: PGlite) {}

  static async open(where = "memory://"): Promise<LabServer> {
    const db = await PGlite.create(where);
    const { rows } = await db.query<{ here: boolean }>(
      "select to_regnamespace('g') is not null here",
    );
    if (!rows[0]!.here)
      await db.transaction(async (tx) => {
        for (const sql of [
          base,
          rules,
          foundation,
          writing,
          client,
          offers,
          cuts,
          bring,
          leads,
          today,
          post,
          form,
          brandForm,
          shelf,
          look,
          delivery,
          filesSql,
          reviewSql,
          daysSql,
          bookSql,
          moneySql,
          studioSql,
          resultsSql,
          movingSql,
          settingsSql,
          tunisSql,
          privateSql,
          visitsSql,
        ])
          await tx.exec(sql);
      });
    return LabServer.#on(db);
  }
  /** The same studio, a second time. What happens in one doesn't happen in the other. */
  async copy(): Promise<LabServer> {
    return LabServer.#on((await this.db.clone()) as PGlite);
  }
  static async #on(db: PGlite): Promise<LabServer> {
    const server = new LabServer(db);
    await db.listen("line", (text) => {
      const { topic, n } = JSON.parse(text) as { topic: string; n: number };
      server.#line.forEach((l) => l.topic === topic && l.tell(n));
      server.#all.forEach((tell) => tell(topic, n));
    });
    return server;
  }

  /** One request, as the API makes it: its own transaction, with the rights of whoever asks. */
  async call(user: string | null, door: string, args: Args = {}, role: Role = "authenticated") {
    if (!/^(next|lead|form|crew|claude|delivery)_[a-z_]+$/.test(door))
      throw new Refused("not_ready");
    const names = Object.keys(args);
    const list = names.map((n, i) => `${n} => $${i + 1}::${CAST[n] ?? "text"}`).join(", ");
    const values = names.map((n) => {
      return CAST[n] === "jsonb" ? JSON.stringify(args[n]) : (args[n] as string | null);
    });
    const as = user || role === "service_role" ? role : "anon";
    try {
      return await this.db.transaction(async (tx) => {
        await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user ?? ""]);
        await tx.exec(`set local role ${as}`);
        const { rows } = await tx.query<{ x: unknown }>(`select public.${door}(${list}) x`, values);
        return rows[0]?.x ?? null;
      });
    } catch (e) {
      const { code = "", message = "" } = e as { code?: string; message?: string };
      throw reason({ status: 400, code, message });
    }
  }

  /** What the worker does with a client's link. Gives back the login. */
  async openLink(secret: string, device: string): Promise<string> {
    const args = { p_hash: await fingerprint(secret), p_opener: await fingerprint(device) };
    const seat = await this.call(null, "next_open_link", args, "service_role");
    const user = (seat as { user: string | null }).user ?? (await this.login());
    await this.call(null, "next_opened", { ...args, p_user: user }, "service_role");
    return user;
  }

  async login(id: string = crypto.randomUUID()): Promise<string> {
    await this.db.query("insert into auth.users (id) values ($1)", [id]);
    return id;
  }

  async hears(user: string | null, topic: string): Promise<boolean> {
    if (!user) return false;
    return this.db.transaction(async (tx) => {
      await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [user]);
      const { rows } = await tx.query<{ x: boolean }>("select g.hears($1) x", [topic]);
      return rows[0]!.x;
    });
  }

  hearAll(tell: (topic: string, n: number) => void): void {
    this.#all.add(tell);
  }
  hear(topic: string, tell: (n: number) => void): () => void {
    const listener = { topic, tell };
    this.#line.add(listener);
    return () => void this.#line.delete(listener);
  }
}
