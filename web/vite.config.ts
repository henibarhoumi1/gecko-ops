import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { env } from "node:process";
import { fileURLToPath, URL } from "node:url";
import react from "@vitejs/plugin-react";
import type { Plugin } from "vite";
import { defineConfig } from "vitest/config";

// Which Supabase project the built app talks to. The live app (built from main) uses the build variables
// VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY set in Cloudflare. Pull-request previews (Cloudflare builds
// of any other branch) and the gecko-app-testing worker (built with GECKO_BACKEND=testing) use the testing
// project instead, which holds fake data only. Both values below are public: the anon key ships to every
// browser that opens the app.
const TESTING_BACKEND = {
  url: "https://tqfqmywqgzkifjnaszyu.supabase.co",
  anonKey:
    "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRxZnFteXdxZ3praWZqbmFzenl1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTgyMjc5ODYsImV4cCI6MjExMzgwMzk4Nn0.5un2D4ywzsYphMI73C6bOwGIlI-7mZdYi7mV0oHoWdY",
};
// "release" is the branch the live app builds from (deploy-production moves it after the database is updated).
const LIVE_BRANCHES = ["main", "release", "production"];
const branch = env.WORKERS_CI_BRANCH;
if (env.GECKO_BACKEND === "testing" || (branch && !LIVE_BRANCHES.includes(branch))) {
  env.VITE_SUPABASE_URL = TESTING_BACKEND.url;
  env.VITE_SUPABASE_ANON_KEY = TESTING_BACKEND.anonKey;
}

// The new app (src/next) can be tried on made-up people in a preview and in local development, never in the live build.
const tryIt =
  env.GECKO_BACKEND === "testing" || (branch ? !LIVE_BRANCHES.includes(branch) : !env.CI);

/** In development, /next/anything is the new app's page, as the worker does it online. */
const nextPage: Plugin = {
  name: "next-page",
  configureServer(server) {
    server.middlewares.use((req, _res, go) => {
      if (/^\/(next(\/|\?|$)|(for|call)\/)/.test(req.url ?? "")) req.url = "/next.html";
      go();
    });
  },
};

/**
 * The new app opens without signal. This writes /next-sw.js, with every file its page may ask for, so a phone has them all before
 * the day it needs them. Left out: what reads a PDF, which nobody does on set, and the made-up studio.
 */
const offline: Plugin = {
  name: "next-offline",
  apply: "build",
  generateBundle(_options, bundle) {
    const files = new Set<string>();
    const add = (name: string) => {
      const chunk = bundle[name];
      if (files.has(name) || chunk?.type !== "chunk") return;
      if (chunk.moduleIds.some((id) => /pdfjs-dist|pglite|\/next\/lab\//.test(id))) return;
      files.add(name);
      chunk.viteMetadata?.importedCss.forEach((x) => files.add(x));
      [...chunk.imports, ...chunk.dynamicImports].forEach(add);
    };
    for (const chunk of Object.values(bundle))
      if (chunk.type === "chunk" && chunk.isEntry && chunk.facadeModuleId?.endsWith("/next.html"))
        add(chunk.fileName);
    if (!files.size)
      this.error("The new app's page wasn't found, so it could not open without signal.");
    const list = [
      ...[...files].sort().map((f) => `/${f}`),
      "/fonts/instrument-sans.woff2",
      "/fonts/instrument-serif.woff2",
      "/fonts/cairo-arabic.woff2",
    ];
    const source = readFileSync(new URL("./src/next/offline/sw.js", import.meta.url), "utf8");
    const version = createHash("sha256").update(source).update(list.join()).digest("hex");
    this.emitFile({
      type: "asset",
      fileName: "next-sw.js",
      source: source
        .replace("__FILES__", JSON.stringify(list))
        .replace("__VERSION__", JSON.stringify(version.slice(0, 12))),
    });
  },
};

export default defineConfig({
  plugins: [react(), nextPage, offline],
  define: { __TRY_IT__: JSON.stringify(tryIt) },
  // The new app's page sits beside the live app's. They share nothing but the build.
  build: {
    rollupOptions: {
      input: ["index.html", "next.html"].map((p) =>
        fileURLToPath(new URL(`./${p}`, import.meta.url)),
      ),
    },
  },
  // The try-it mode carries its own PostgreSQL, which must not be rewritten.
  optimizeDeps: { exclude: ["@electric-sql/pglite"] },
  server: { fs: { allow: [".."] } },
  resolve: { alias: { "@": fileURLToPath(new URL("./src", import.meta.url)) } },
  test: {
    environment: "jsdom",
    globals: true,
    setupFiles: ["./src/test/setup.ts"],
  },
});
