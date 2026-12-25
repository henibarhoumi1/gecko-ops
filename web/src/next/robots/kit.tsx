// The robots press the real screens. Behind them is the real database code, in the page, and a device that can lose its signal.
import "fake-indexeddb/auto";
import { IDBFactory } from "fake-indexeddb";
import { configure, render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Store } from "../data/store";
import type { Wire } from "../data/wire";
import { labDevice } from "../lab/device";
import { PEOPLE, doing, emptyMonth, fullMonth, newStudio, type Doing } from "../lab/people";
import { LabServer } from "../lab/server";
import { App } from "../pages/App";
import { WORDS, setLang, type Lang } from "../words";

export { PEOPLE };
// A whole database starts for each file, and the first screen waits for it.
vi.setConfig({ testTimeout: 30_000 });
configure({ asyncUtilTimeout: 5000 });
export const LANGS: Lang[] = ["en", "fr"];

// jsdom draws dialogs but can't open them as windows.
HTMLDialogElement.prototype.showModal ??= function (this: HTMLDialogElement) {
  this.setAttribute("open", "");
};
HTMLDialogElement.prototype.close ??= function (this: HTMLDialogElement) {
  this.removeAttribute("open");
};

/** The founder has a login and nothing else happened. */
const first = once(async () => {
  const server = await LabServer.open();
  await newStudio(server);
  return { server, at: {} as Empty };
});
type Empty = Omit<Awaited<ReturnType<typeof emptyMonth>>, "doing">;
const empty = once(async () => {
  const server = await (await first()).server.copy();
  const { brand, month, person, secret } = await emptyMonth(server);
  return { server, at: { brand, month, person, secret } };
});
const full = once(async () => {
  const { server: before, at } = await empty();
  const server = await before.copy();
  return { server, at, reels: await fullMonth(server, at.month) };
});
function once<T>(make: () => Promise<T>) {
  let made: Promise<T> | undefined;
  return () => (made ??= make());
}

export interface Stage extends Empty {
  server: LabServer;
  doing: Doing;
  /** One number out of the database. */
  count(sql: string, args?: unknown[]): Promise<number>;
}
/** A studio of its own for each test. */
export async function stage(what: "first" | "empty" | "full"): Promise<Stage> {
  const made = await { first, empty, full }[what]();
  const server = await made.server.copy();
  return {
    ...made.at,
    server,
    doing: doing(server),
    async count(sql, args = []) {
      const { rows } = await server.db.query<{ n: number }>(`select count(*)::int n ${sql}`, args);
      return rows[0]!.n;
    },
  };
}

/** A new device: nothing kept on it. */
export const cleanDevice = () => {
  globalThis.indexedDB = new IDBFactory();
};

interface Visit {
  lang: Lang;
  as?: string | null;
  path?: string;
  wire?: (real: Wire) => Partial<Wire>;
}
/** Somebody opens the app in a browser. */
export function visit(server: LabServer, { lang, as = null, path = "/next/", wire }: Visit) {
  setLang(lang);
  history.replaceState(null, "", path);
  const device = labDevice(server, { user: as });
  const store = new Store(
    { ...device.wire, ...wire?.(device.wire) },
    {
      pause: (_ms, wake) =>
        new Promise<void>((go) => {
          const t = setTimeout(go, 15);
          wake.addEventListener("abort", () => (clearTimeout(t), go()), { once: true });
        }),
    },
  );
  const hand = userEvent.setup();
  const { unmount } = render(<App store={store} />);
  const w = WORDS[lang];
  return {
    device,
    store,
    hand,
    w,
    close: unmount,
    press: async (name: string | RegExp, inside: HTMLElement = document.body) =>
      hand.click(await within(inside).findByRole("button", { name })),
    sees: async (text: string | RegExp) =>
      expect(await screen.findByText(text)).toBeInTheDocument(),
    title: async (text: string | RegExp) =>
      expect(await screen.findByRole("heading", { name: text })).toBeInTheDocument(),
    window: (name: string | RegExp) => screen.findByRole("dialog", { name }),
    /** Everything on this device has reached the server. */
    settled: () => waitFor(() => expect(store.get()).toMatchObject({ waiting: 0, silent: false })),
  };
}
export const path = () => location.pathname + location.search + location.hash;
/** Gives everything that was going to happen the time to happen, to be sure that nothing did. */
export const aWhile = (ms = 80) => new Promise((go) => setTimeout(go, ms));
