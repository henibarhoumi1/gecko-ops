import {
  createClient,
  isAuthRetryableFetchError,
  type SupabaseClient,
} from "@supabase/supabase-js";
import type { BackendConfig } from "@/lib/env";
import { Offline, Refused, reason, type Going, type Space, type Wire } from "./wire";

const LAST = "gecko-next-who";

/** The real server: Supabase for sign-in, the doors and the live line, and our worker for a client's link. */
export function supabaseWire(config: BackendConfig): Wire {
  // Its own drawer on the device: signing in here doesn't sign anybody out of the live app, nor the other way round.
  const db: SupabaseClient = createClient(config.url, config.anonKey, {
    auth: {
      persistSession: true,
      autoRefreshToken: true,
      detectSessionInUrl: true,
      storageKey: "gecko-next",
    },
  });
  const remember = (id: string | null) => {
    try {
      if (id) localStorage.setItem(LAST, id);
      else localStorage.removeItem(LAST);
    } catch {
      // storage is closed: only the offline start is lost
    }
  };
  const who = async () => {
    const { data, error } = await db.auth.getSession();
    if (data.session) {
      remember(data.session.user.id);
      return data.session.user.id;
    }
    // The login ran out while there was no signal. It isn't gone: it renews when the signal is back.
    if (error && isAuthRetryableFetchError(error)) {
      try {
        return localStorage.getItem(LAST);
      } catch {
        return null;
      }
    }
    return null;
  };

  /** Our worker's side of the files. It asks the database with this person's own login. */
  const worker = async <T>(
    method: string,
    path: string,
    body?: object,
    side = "files",
  ): Promise<T> => {
    const { data } = await db.auth.getSession();
    let res: Response;
    try {
      res = await fetch(`/api/next/${side}${path}`, {
        method,
        headers: {
          "content-type": "application/json",
          ...(data.session && { authorization: `Bearer ${data.session.access_token}` }),
        },
        body: body && JSON.stringify(body),
      });
    } catch {
      throw new Offline();
    }
    const answer = (await res.json().catch(() => ({}))) as { error?: string };
    if (res.ok) return answer as T;
    throw filesNo(res.status, answer.error);
  };
  // The first answer gives this browser its key. Two first answers at once would give it two, and only one is kept.
  let first: Promise<unknown> | undefined;
  const ticket = async <T>(what: object): Promise<T> => {
    await first?.catch(() => {});
    const asked = worker<T>("POST", "", what, "watch");
    first ??= asked.catch(() => (first = undefined));
    return asked;
  };
  // Asked for a moment before it is needed: a page that is going has no time to wait for it.
  let login: string | null | undefined;
  const mark = (on: boolean) =>
    fetch("/api/next/visit/ours", {
      method: "POST",
      body: JSON.stringify({ on }),
      keepalive: true,
    });
  const address = async (id: string, keep: boolean) => {
    const at = await worker<{ url?: string; key?: string; name?: string }>("POST", `/${id}/open`, {
      keep,
    });
    if (at.url) return at.url;
    const { data, error } = await db.storage
      .from("files")
      .createSignedUrl(at.key ?? "", 3600, keep ? { download: at.name } : undefined);
    if (data) return data.signedUrl;
    throw reason({
      status: Number((error as { status?: number }).status ?? 0),
      message: error.message,
    });
  };

  return {
    who,
    async call<T>(door: string, args: Record<string, unknown> = {}) {
      const { data, error, status } = await db.rpc(door, args);
      if (error) throw reason({ status, code: error.code, message: error.message });
      return data as T;
    },
    onWho(tell) {
      const { data } = db.auth.onAuthStateChange((event, session) => {
        if (event === "SIGNED_OUT") remember(null);
        if (event === "SIGNED_OUT" || event === "SIGNED_IN") tell(session?.user.id ?? null);
      });
      return () => data.subscription.unsubscribe();
    },
    async askLink(email) {
      const { error } = await db.auth.signInWithOtp({
        email,
        options: { shouldCreateUser: false, emailRedirectTo: `${location.origin}/next/` },
      });
      if (!error) return;
      if (isAuthRetryableFetchError(error)) throw new Offline();
      if (error.status === 429) throw new Refused("slow_down");
      if (/signups not allowed/i.test(error.message)) throw new Refused("email_unknown");
      throw new Refused(error.message);
    },
    async openLink(secret) {
      let res: Response;
      try {
        res = await fetch("/api/next/open", {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ secret, device: deviceKey() }),
        });
      } catch {
        throw new Offline();
      }
      const body = (await res.json().catch(() => ({}))) as { token?: string; error?: string };
      if (!res.ok || !body.token) {
        const said = body.error === "no_answer" ? undefined : body.error;
        throw reason({ status: res.status, code: said ? "P0001" : "", message: said });
      }
      const { error } = await db.auth.verifyOtp({ token_hash: body.token, type: "magiclink" });
      if (error)
        throw isAuthRetryableFetchError(error) ? new Offline() : new Refused(error.message);
    },
    async leave() {
      void mark(false).catch(() => {});
      await db.auth.signOut({ scope: "local" });
    },
    async put(shelf, path, file) {
      const { error } = await db.storage
        .from(shelf)
        .upload(path, file, { contentType: file.type, cacheControl: "31536000" });
      if (!error) return;
      const status = Number((error as { status?: number }).status ?? 0);
      throw reason({ status, message: error.message });
    },
    start: (file) => worker<Going>("POST", "", file),
    async part(going, n, piece, sent) {
      if (going.store === "shelf") {
        const { error } = await db.storage
          .from("files")
          .upload(going.key, piece, { contentType: piece.type });
        const status = Number((error as { status?: number } | null)?.status ?? 0);
        // It was there already: the last answer got lost, the file didn't.
        if (!error || status === 409 || /already exists/i.test(error.message))
          return sent(piece.size);
        throw reason({ status, message: error.message });
      }
      const { data } = await db.auth.getSession();
      await sendPart(
        `/api/next/files/${going.id}/${n}`,
        piece,
        data.session?.access_token ?? "",
        sent,
      );
    },
    done: async (going) => void (await worker("POST", `/${going.id}/done`)),
    keep: (id) => address(id, true),
    async space() {
      type All = Record<Space["store"], { used: number; all: number }> & {
        files: Space["months"];
      };
      const [{ data, error, status }, { store }] = await Promise.all([
        db.rpc("next_space"),
        worker<{ store: Space["store"] }>("GET", ""),
      ]);
      if (error) throw reason({ status, code: error.code, message: error.message });
      const all = data as All;
      return { ...all[store], store, months: all.files };
    },
    async watch(file) {
      if (file.startsWith("files/")) return address(file.slice(6), false);
      const [shelf = "", ...path] = file.split("/");
      const { data, error } = await db.storage.from(shelf).createSignedUrl(path.join("/"), 3600);
      if (data) return data.signedUrl;
      const status = Number((error as { status?: number }).status ?? 0);
      throw reason({ status, message: error.message });
    },
    show: async (file) => (await ticket<{ url: string }>({ file })).url,
    films: async (code) => (await ticket<{ at: Record<string, string> }>({ code })).at,
    async visit(code, id, visit, going) {
      const body = JSON.stringify({ code, id, visit });
      if (going) {
        // Who is signed in isn't known yet: better a second lost than one of ours counted.
        if (login === undefined) return true;
        if (login === null && navigator.sendBeacon?.("/api/next/visit", body)) return true;
      } else login = (await db.auth.getSession()).data.session?.access_token ?? null;
      let res: Response;
      try {
        res = await fetch("/api/next/visit", {
          ...{ method: "POST", body, keepalive: true },
          headers: login ? { authorization: `Bearer ${login}` } : {},
        });
      } catch {
        throw new Offline();
      }
      const answer = (await res.json().catch(() => ({}))) as { counted?: boolean; error?: string };
      if (res.ok) return answer.counted === true;
      // An old login is renewed before the next one goes.
      throw res.status === 401 ? new Offline() : filesNo(res.status, answer.error);
    },
    ours: async () => void (await mark(true)),
    async take(paths) {
      const { error } = await db.storage.from("deliveries").remove(paths);
      if (!error) return;
      const status = Number((error as { status?: number }).status ?? 0);
      throw reason({ status, message: error.message });
    },
    async file(path, name) {
      return db.storage.from("offers").getPublicUrl(path, name ? { download: name } : undefined)
        .data.publicUrl;
    },
    hear(topic, news, joined) {
      const line = db
        .channel(topic, { config: { private: true } })
        .on("broadcast", { event: "new" }, ({ payload }) => news(Number(payload?.n)));
      // The line needs to know who is asking before it lets them listen.
      const listen = () =>
        line.subscribe((state) => {
          if (state === "SUBSCRIBED") joined();
        });
      void db.realtime.setAuth().then(listen, listen);
      return () => void db.removeChannel(line);
    },
  };
}

const filesNo = (status: number, said = "") =>
  // Something in the middle got lost. Asking again from the start puts it right.
  status === 409 || said === "no_answer"
    ? new Offline()
    : reason({ status, code: said && status !== 401 ? "P0001" : "", message: said });

/** One part, with how much of it has left. A line that stands still for half a minute counts as cut. */
function sendPart(to: string, piece: Blob, token: string, sent: (bytes: number) => void) {
  return new Promise<void>((yes, no) => {
    const x = new XMLHttpRequest();
    let quiet = setTimeout(() => x.abort(), 30_000);
    const alive = () => {
      clearTimeout(quiet);
      quiet = setTimeout(() => x.abort(), 30_000);
    };
    x.open("PUT", to);
    x.setRequestHeader("authorization", `Bearer ${token}`);
    x.upload.onprogress = (e) => (alive(), sent(e.loaded));
    x.onerror = x.onabort = () => (clearTimeout(quiet), no(new Offline()));
    x.onload = () => {
      clearTimeout(quiet);
      if (x.status < 300) return yes();
      let said = "";
      try {
        said = (JSON.parse(x.responseText) as { error?: string }).error ?? "";
      } catch {
        // not one of ours: a page from something in between
      }
      no(filesNo(x.status, said));
    };
    x.send(piece);
  });
}

/** Tells the server that it is the same device asking again, when the first answer got lost. */
function deviceKey(): string {
  const make = () => crypto.randomUUID() + crypto.randomUUID();
  try {
    const kept = sessionStorage.getItem("gecko-next-device") ?? make();
    sessionStorage.setItem("gecko-next-device", kept);
    return kept;
  } catch {
    return (fallback ??= make());
  }
}
let fallback: string | undefined;
