import {
  createClient,
  isAuthRetryableFetchError,
  type SupabaseClient,
} from "@supabase/supabase-js";
import type { BackendConfig } from "@/lib/env";
import { Offline, Refused, reason, type Wire } from "./wire";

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
    async watch(file) {
      const [shelf = "", ...path] = file.split("/");
      const { data, error } = await db.storage.from(shelf).createSignedUrl(path.join("/"), 3600);
      if (data) return data.signedUrl;
      const status = Number((error as { status?: number }).status ?? 0);
      throw reason({ status, message: error.message });
    },
    async take(paths) {
      const { error } = await db.storage.from("deliveries").remove(paths);
      if (!error) return;
      const status = Number((error as { status?: number }).status ?? 0);
      throw reason({ status, message: error.message });
    },
    async file(path, name, shelf = "offers") {
      return db.storage.from(shelf).getPublicUrl(path, name ? { download: name } : undefined).data
        .publicUrl;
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
