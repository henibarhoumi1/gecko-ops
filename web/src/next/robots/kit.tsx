// The robots press the real screens. Behind them is the real database code, in the page, and a device that can lose its signal.
import "fake-indexeddb/auto";
import { IDBFactory } from "fake-indexeddb";
import { act, cleanup, configure, render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Store } from "../data/store";
import type { Wire } from "../data/wire";
import { labDevice } from "../lab/device";
import { PEOPLE, doing, emptyMonth, fullMonth, newStudio, type Doing } from "../lab/people";
import { LabServer } from "../lab/server";
import { TextSelection } from "prosemirror-state";
import { editors } from "../write/desk";
import { App } from "../pages/App";
import "../pages/MonthPage"; // it comes by itself in a browser; here it is ready, so no test waits for a download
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
// Nor does it know where anything is. The page asks when it scrolls to the cursor.
Range.prototype.getClientRects ??= () => [] as unknown as DOMRectList;
Range.prototype.getBoundingClientRect ??= () => new DOMRect();
Element.prototype.scrollIntoView ??= () => {};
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
  /** The reels of a full month. */
  reels: Record<string, string>;
  server: LabServer;
  doing: Doing;
  /** One number out of the database. */
  count(sql: string, args?: unknown[]): Promise<number>;
}
// A database is some eighty megabytes. Each one goes when its test is over, after the page that was asking it.
const used: LabServer[] = [];
afterEach(async () => {
  cleanup();
  await aWhile(0);
  for (const s of used.splice(0)) await s.db.close().catch(() => {});
});
/** A studio of its own for each test. */
export async function stage(what: "first" | "empty" | "full"): Promise<Stage> {
  const made: { server: LabServer; at: Empty; reels?: Record<string, string> } = await {
    first,
    empty,
    full,
  }[what]();
  const server = await made.server.copy();
  used.push(server);
  return {
    ...made.at,
    reels: made.reels ?? {},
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
export function visit(server: LabServer, { lang, as = null, path, wire }: Visit) {
  setLang(lang);
  // Most tests are about the months. Gecko's first page is the day, and has its own.
  const team = as && as !== PEOPLE.client && as !== PEOPLE.stranger;
  history.replaceState(null, "", path ?? (team ? "/next/months" : "/next/"));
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
    /** A reel on the page, by its name. */
    reel: async (name: string | RegExp) => {
      const title = await screen.findByRole("heading", { level: 3, name });
      return title.closest<HTMLElement>("[data-reel]")!;
    },
    /** Puts the cursor at the end of a line, or of a title. */
    async cursor(text: string, reel?: string) {
      const view = await pen();
      let at = -1;
      view.state.doc.descendants((n, pos) => {
        if (n.type.name === "reel") return !reel || n.attrs.id === reel;
        if (n.isTextblock && n.textContent === text) at = pos + 1 + n.content.size;
        return true;
      });
      expect(at, text).toBeGreaterThan(0);
      act(() =>
        view.dispatch(view.state.tr.setSelection(TextSelection.create(view.state.doc, at))),
      );
    },
    /** Writes where the cursor is. Words, and keys in braces: {Enter}, {Tab}, {Ctrl z}. */
    async write(text: string) {
      const view = await pen();
      for (const bit of text.match(/\{[^}]+\}|[^{]+/g) ?? [])
        act(() => {
          // What a page answers to letters, before it writes them.
          const { from, to } = view.state.selection;
          if (bit === "{/}" || bit === "{@}") {
            const heard = view.someProp("handleTextInput", (f) =>
              f(view, from, to, bit[1]!, () => view.state.tr),
            );
            return expect(heard).toBe(true);
          }
          if (!bit.startsWith("{"))
            return view.dispatch(view.state.tr.insertText(bit).scrollIntoView());
          const [key, ...held] = bit.slice(1, -1).split(" ").reverse() as [string, ...string[]];
          const e = new KeyboardEvent("keydown", {
            key,
            ctrlKey: held.includes("Ctrl"),
            shiftKey: held.includes("Shift"),
            altKey: held.includes("Alt"),
          });
          const done = view.someProp("handleKeyDown", (f) => f(view, e));
          expect(done, bit).toBe(true);
        });
    },
    /** The page as it stands: every line with its kind. */
    async page() {
      const view = await pen();
      const out: string[] = [];
      view.state.doc.descendants((n) => {
        if (n.isTextblock) out.push(`${(n.attrs.kind as string) ?? "title"}: ${n.textContent}`);
        return !n.isTextblock;
      });
      return out;
    },
    window: (name: string | RegExp) => screen.findByRole("dialog", { name }),
    /** Everything on this device has reached the server. */
    settled: () =>
      waitFor(() => {
        expect(store.typist.pending).toEqual([]);
        expect(store.get()).toMatchObject({ waiting: 0, silent: false });
      }),
  };
}
const pen = async () => {
  const page = await screen.findByRole("textbox", { name: /The page|La page/ });
  return editors.get(page)!;
};
export const path = () => location.pathname + location.search + location.hash;
/** Gives everything that was going to happen the time to happen, to be sure that nothing did. */
export const aWhile = (ms = 80) => new Promise((go) => setTimeout(go, ms));
