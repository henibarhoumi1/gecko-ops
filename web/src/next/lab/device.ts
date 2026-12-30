import { Offline, Refused, type Going, type Space, type Wire } from "../data/wire";
import * as files from "./files";
import type { LabServer } from "./server";

/** The parts of the server that a device talks to. In the try-it mode they may live in another tab. */
export type Host = Pick<LabServer, "call" | "openLink" | "hears" | "hear">;

export interface Device {
  wire: Wire;
  /** Signal, on or off. */
  signal(on: boolean): void;
  /** The next answers reach the server and get lost on the way back. */
  lose(answers: number): void;
  be(user: string | null): void;
  readonly calls: { door: string; args: Record<string, unknown> }[];
}

interface Start {
  user?: string | null;
  keep?: (id: string | null) => void;
}

/** One device: who is signed in on it, and whether it has signal. */
export function labDevice(host: Host, start: Start = {}): Device {
  let user = start.user ?? null;
  let up = true;
  let losing = 0;
  const calls: Device["calls"] = [];
  const watchers = new Set<(id: string | null) => void>();
  const lines = new Set<{ join: () => void }>();
  const be = (id: string | null) => {
    if (id === user) return;
    user = id;
    start.keep?.(id);
    watchers.forEach((f) => f(id));
  };
  const through = async <T>(work: () => Promise<T>): Promise<T> => {
    if (!up) throw new Offline();
    const answer = await work();
    if (losing > 0) {
      losing--;
      throw new Offline();
    }
    if (!up) throw new Offline();
    return answer;
  };
  const wire: Wire = {
    call: <T>(door: string, args: Record<string, unknown> = {}) =>
      through(() => {
        calls.push({ door, args });
        return host.call(user, door, args) as Promise<T>;
      }),
    who: async () => user,
    onWho(tell) {
      watchers.add(tell);
      return () => void watchers.delete(tell);
    },
    // Nothing is emailed in here. An address that starts with "nobody" stands for one without a login.
    askLink: (email) =>
      through(async () => {
        if (email.startsWith("nobody")) throw new Refused("email_unknown");
      }),
    openLink: async (secret) => be(await through(() => host.openLink(secret, "this device"))),
    leave: async () => be(null),
    put: (shelf, path, file) =>
      through(() => files.put(shelf === "offers" ? path : `${shelf}/${path}`, file)),
    // What the worker does with R2, with the browser's own cache as the bucket.
    start: ({ id, kind, on, ...file }) =>
      through(async () => {
        const args = { p_id: id, p_kind: kind, p_on: on, p_store: "r2", p_data: file };
        const row = (await host.call(user, "next_file_start", args)) as Going;
        return { ...row, part: 8 * 1024 * 1024 };
      }),
    part: (going, n, piece, sent) =>
      through(async () => {
        sent(Math.floor(piece.size / 2));
        await files.put(`${going.key}.${n}`, piece);
        const args = { p_id: going.id, p_data: { n, etag: `${n}` } };
        await host.call(user, "next_file_part", args);
        sent(piece.size);
      }),
    done: (going) =>
      through(async () => {
        const row = (await host.call(user, "next_file_part", {
          p_id: going.id,
          p_data: {},
        })) as { parts: unknown[]; done: boolean };
        if (!row.done) await files.join(going.key, row.parts.length);
        await host.call(user, "next_file_done", { p_id: going.id });
      }),
    keep: (id) =>
      through(async () => {
        const row = (await host.call(user, "next_file_open", { p_id: id })) as { key: string };
        return files.read(row.key);
      }),
    space: () =>
      through(async () => {
        const x = (await host.call(user, "next_space")) as {
          r2: { used: number; all: number };
          files: Space["months"];
        };
        return { ...x.r2, store: "r2", months: x.files };
      }),
    watch: (file) =>
      through(async () => {
        if (file.startsWith("files/")) {
          const args = { p_id: file.slice(6) };
          const row = (await host.call(user, "next_file_open", args)) as { key: string };
          return files.read(row.key);
        }
        const paper = /^papers\/(.+)$/.exec(file)?.[1];
        const may = paper
          ? host.call(user, "next_may_paper", { p_name: paper })
          : host.call(user, "next_may_watch", { p_file: file });
        if (!(await may)) throw new Refused("not_found");
        return files.read(file);
      }),
    show: (file) => {
      const shown = /^deliveries\/(.+)$/.exec(file)?.[1];
      if (!shown) return wire.watch(file);
      return through(async () => {
        if (!(await host.call(user, "next_may_deliver", { p_name: shown })))
          throw new Refused("not_found");
        return files.read(file);
      });
    },
    films: (code) =>
      through(async () => {
        const x = (await host.call(user, "lead_offer", { p_code: code })) as {
          files?: { file: string; still: string }[];
        };
        if (!x.files) throw new Refused("not_found");
        const all = x.files.flatMap((f) => [f.file, f.still]).filter(Boolean);
        const read = async (path: string) => [path, await files.read(`deliveries/${path}`)];
        return Object.fromEntries(await Promise.all(all.map(read))) as Record<string, string>;
      }),
    take: (paths) =>
      through(async () => {
        for (const path of paths) {
          if (!(await host.call(user, "next_may_deliver", { p_name: path, p_take: true })))
            throw new Refused("not_now");
          await files.drop(`deliveries/${path}`);
        }
      }),
    file: (path) => files.read(path),
    visit: (code, id, now) =>
      through(async () => {
        const args = { p_code: code, p_visit: id, p_data: now };
        return (await host.call(user, "delivery_seen", args)) as boolean;
      }),
    ours: async () => {},
    hear(topic, news, joined) {
      let off = () => {};
      let may = false;
      const line = {
        join: () => {
          if (!may) return;
          off();
          off = host.hear(topic, (n) => up && news(n));
          joined();
        },
      };
      lines.add(line);
      void host.hears(user, topic).then((yes) => {
        may = yes && lines.has(line);
        if (up) line.join();
      });
      return () => {
        lines.delete(line);
        off();
      };
    },
  };
  return {
    wire,
    calls,
    be,
    lose: (n) => void (losing = n),
    signal(on) {
      up = on;
      if (!on) return;
      lines.forEach((l) => l.join());
      window.dispatchEvent(new Event("online"));
    },
  };
}
