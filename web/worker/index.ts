// The app's worker. It serves the built app, and under /api/ it carries files, opens clients' links and answers Claude. It never
// decides who may see what: it asks the database with the signed-in person's own token every time.
import { claude, isClaude } from "./claude";
import { files, isFiles } from "./files";
import { front } from "./front";
import { HttpError, keepAliveRequest } from "./lib";
import { isNextPage, nextPage, openLink } from "./next";
import type { Env } from "./types";

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (!url.pathname.startsWith("/api/") && !isNextPage(url.pathname))
      return front(request) ?? env.ASSETS.fetch(request);
    try {
      if (isNextPage(url.pathname)) return await nextPage(request, env);
      return await api(request, env, url.pathname);
    } catch (error) {
      if (error instanceof HttpError) return json({ error: error.message }, error.status);
      console.error(error);
      return json({ error: "server_error" }, 500);
    }
  },

  // Once a day (wrangler.jsonc, "triggers"), so the free database never pauses. A failed ping shows as a
  // failed run in the worker's logs.
  async scheduled(_controller: unknown, env: Env): Promise<void> {
    const { url, init } = keepAliveRequest(env.SUPABASE_URL, env.SUPABASE_ANON_KEY);
    const res = await fetch(url, init);
    if (!res.ok) throw new Error(`keep_alive_failed: ${res.status}`);
  },
};

async function api(request: Request, env: Env, path: string): Promise<Response> {
  if (path === "/api/next/open") return openLink(request, env);
  if (isFiles(path)) return files(request, env);
  if (isClaude(path)) return claude(request, env);
  throw new HttpError(404, "not_found");
}

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "content-type": "application/json",
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    },
  });
}
