import { fireEvent, screen, waitFor, within } from "@testing-library/react";
import { Offline } from "../data/wire";
import { inOrder, kindOf, sizeOf, titleOf } from "../delivery/delivery";
import { codeFor, isDelivery, offerPath } from "../offer/address";
import "../pages/DeliveryPage";
import "../pages/OfferPage";
import { LANGS, PEOPLE, cleanDevice, stage, visit, type Stage } from "./kit";

// jsdom plays no video. In a browser the facts come out of the file itself; here they are given.
vi.mock("../delivery/media", () => ({
  readVideo: async (f: File) =>
    f.name.includes("strange")
      ? null
      : { w: 720, h: 1280, seconds: 24.5, still: new Blob(["still"], { type: "image/jpeg" }) },
  readPicture: async () => ({ w: 1080, h: 1350, seconds: 0, still: null }),
}));
beforeEach(() => {
  cleanDevice();
  localStorage.clear();
});
const F = PEOPLE.founder;
const SECRET = "https://drive.example/the-4k-files";
const a = (name: string, size = 10) => {
  const f = new File(["x"], name);
  Object.defineProperty(f, "size", { value: size });
  return f;
};

/** A delivery that is ready but for the money. */
const ready = async (s: Stage, more: object = {}) => {
  const id = crypto.randomUUID();
  const code = codeFor("Maison Lumière", 10);
  await s.server.call(F, "next_delivery_save", {
    p_id: id,
    p_data: {
      ...{ name: "Maison Lumière", code, lang: "en", due: 750, had: 750, had_on: "2026-11-26" },
      ...{ broll: "https://drive.example/broll", finals: SECRET },
      ...more,
    },
  });
  for (const [n, kind, title] of [
    [1, "video", "The morning jar"],
    [2, "video", "ريحة الصباح"],
    [3, "ad", ""],
    [4, "invoice", ""],
  ] as const) {
    const file = `${crypto.randomUUID()}/${kind}.bin`;
    await s.server.call(F, "next_delivery_file", {
      p_id: crypto.randomUUID(),
      p_data: { delivery: id, kind, title, file, size: 1000, w: 720, h: 1280, pos: n },
    });
  }
  return { id, path: offerPath(code), code };
};
/** Everything this device was ever told, and everything on its page. */
const heard = (told: unknown[]) => JSON.stringify(told) + document.documentElement.outerHTML;

describe.each(LANGS)("a delivery, in %s", (lang) => {
  it("is made in one drop, and watched by one link", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    let lost = 1;
    const v = visit(s.server, {
      ...{ lang, as: F, path: "/next/deliveries" },
      // The first file loses its signal halfway, once.
      wire: (real) => ({
        put: async (...x) => {
          if (x[1].endsWith(".mp4") && lost-- > 0) throw new Offline();
          return real.put(...x);
        },
      }),
    });
    const { w, hand } = v;
    const d = w.delivery;
    await v.press(d.new);
    const win = await v.window(d.new);
    await v.press(d.make, win);
    await v.sees(w.newMonth.needsBrand);
    await hand.type(within(win).getByLabelText(d.forWhom), "Maison Lumière");
    await hand.click(within(win).getByRole("radio", { name: w.lang[lang] }));
    await v.press(d.make, win);
    await v.title("Maison Lumière");
    await v.sees(d.previewsNone);

    const drop = await screen.findByLabelText<HTMLInputElement>(d.choose);
    fireEvent.change(drop, {
      target: {
        files: [
          a("V10_The_last-one.mp4"),
          a("invoice.pdf"),
          a("V02 ريحة الصباح.mp4"),
          a("ad.png"),
          a("notes.txt"),
          a("strange.mov"),
          a("V01_The_morning-jar.mp4"),
          a("heavy.mp4", 60 * 1024 * 1024),
        ],
      },
    });
    await v.sees(d.wrongKind("notes.txt"));
    await v.sees(d.tooBig("heavy.mp4"));
    await waitFor(
      async () => expect(await s.count("from g.delivery_files where not gone")).toBe(5),
      { timeout: 20_000 },
    );
    await v.sees(d.cantPlay("strange.mov"));
    const titles = () => screen.getAllByLabelText<HTMLInputElement>(d.name).map((x) => x.value);
    await waitFor(() =>
      expect(titles()).toEqual(["V01 The morning jar", "V02 ريحة الصباح", "V10 The last one"]),
    );

    // A title is written again, one goes up, one is taken off and comes back.
    const first = screen.getAllByLabelText(d.name)[0]!;
    await hand.clear(first);
    await hand.type(first, "The jar{Enter}");
    await waitFor(async () =>
      expect(await s.count("from g.delivery_files where title = 'The jar'")).toBe(1),
    );
    await v.press(`${d.up}, V10 The last one`);
    await waitFor(() =>
      expect(titles()).toEqual(["The jar", "V10 The last one", "V02 ريحة الصباح"]),
    );
    await waitFor(() =>
      expect(screen.getByRole("button", { name: `${d.takeOff}, V10 The last one` })).toBeEnabled(),
    );
    await v.press(`${d.takeOff}, V10 The last one`);
    await waitFor(() => expect(titles()).toHaveLength(2));
    await v.press(w.done.undo);
    await waitFor(() => expect(titles()).toHaveLength(3));

    // Two links and the money. Half a link is said to be one.
    const finals = screen.getByLabelText(d.finals);
    await hand.type(finals, "drive.example/x");
    fireEvent.blur(finals);
    await v.sees(d.notLink);
    await hand.clear(finals);
    await hand.type(finals, SECRET);
    fireEvent.blur(finals);
    await hand.type(screen.getByLabelText(d.due), "750{Enter}");
    await hand.type(screen.getByLabelText(d.had), "750{Enter}");
    fireEvent.change(screen.getByLabelText(d.hadOn), { target: { value: "2026-11-26" } });
    fireEvent.blur(screen.getByLabelText(d.hadOn));
    await waitFor(async () =>
      expect(
        await s.count(
          "from g.deliveries where finals = $1 and due = 750 and had = 750 and had_on = '2026-11-26'",
          [SECRET],
        ),
      ).toBe(1),
    );
    const link = screen.getByTitle(d.see).getAttribute("href")!;
    expect(link).toMatch(/^\/for\/maison-lumiere-[a-z0-9]{10}$/);
    v.close();

    const c = visit(s.server, { lang: lang === "fr" ? "en" : "fr", path: link });
    await c.title(w.final.title); // in the language it was made for
    await c.press(w.final.watch("The jar"));
    const film = await c.window("The jar");
    await within(film).findByText(w.final.nth(1, 3));
    await c.press(w.final.after, film);
    await c.window("V10 The last one");
  });

  it("the final files stay a secret until it is paid", { timeout: 60_000 }, async () => {
    const s = await stage("empty");
    const { id, path } = await ready(s, { lang });
    const told: unknown[] = [];
    const listen = () =>
      visit(s.server, {
        ...{ lang, path },
        wire: (real) => ({
          call: async (...x) => {
            const got = await real.call(...x);
            told.push(got);
            return got as never;
          },
        }),
      });
    let c = listen();
    const { w } = c;
    const f = w.final;
    await c.sees(f.finalsShut);
    await c.sees(f.due);
    expect(screen.getByRole("link", { name: f.invoiceGo })).toHaveAttribute("target", "_blank");
    expect(screen.getByRole("link", { name: f.brollGo })).toHaveAttribute(
      "href",
      "https://drive.example/broll",
    );
    expect(heard(told)).not.toMatch(/the-4k|finals"/);
    expect(screen.queryByRole("link", { name: f.finalsGo })).toBeNull();
    // Watch only: nothing to write in, and no button but the languages, the videos and the ad, which opens on the page.
    expect(screen.queryByRole("textbox")).toBeNull();
    expect(
      screen.getAllByRole("button").map((b) => b.getAttribute("aria-label") ?? b.textContent),
    ).toEqual([
      ...[w.lang.fr, w.lang.en, f.watch("The morning jar"), f.watch("ريحة الصباح")],
      f.adOpen,
    ]);
    expect(screen.queryByRole("link", { name: f.adOpen })).toBeNull();

    // The founder says the money is here, while the page is open on their phone.
    await s.server.call(F, "next_delivery_paid", { p_id: id, p_done: true });
    fireEvent(document, new Event("visibilitychange"));
    expect(await screen.findByRole("link", { name: f.finalsGo })).toHaveAttribute("href", SECRET);
    await c.sees(f.settled);
    c.close();

    // And that it isn't, after all.
    const v = visit(s.server, { lang, as: F, path: `/next/deliveries/${id}` });
    await v.press(w.delivery.notAfterAll);
    await v.sees(w.delivery.shutAgain);
    v.close();
    told.length = 0;
    c = listen();
    await c.sees(f.finalsShut);
    expect(heard(told)).not.toMatch(/the-4k|finals"/);
    c.close();

    const again = visit(s.server, { lang, as: F, path: `/next/deliveries/${id}` });
    await again.press(new RegExp(w.delivery.arrived));
    await again.sees(w.delivery.arrivedNow);
    await again.sees(w.delivery.finalsOpen);
    expect(await s.count("from g.deliveries where paid_at is not null")).toBe(1);
  });

  it("a wrong link, a closed one, and no signal each say what to do", async () => {
    const s = await stage("empty");
    const { id, path } = await ready(s, { lang });
    const wrong = visit(s.server, { lang, path: "/for/maison-lumiere-zzzzzzzzzz" });
    await wrong.title(wrong.w.final.goneTitle);
    wrong.close();
    const v = visit(s.server, { lang, as: F, path: `/next/deliveries/${id}` });
    await v.press(v.w.delivery.shut);
    await v.sees(v.w.delivery.shutNow);
    v.close();
    const shut = visit(s.server, { lang, path });
    await shut.title(shut.w.final.goneTitle);
    shut.close();
    await s.server.call(F, "next_delivery_save", { p_id: id, p_data: { closed: false } });
    let down = true;
    const off = visit(s.server, {
      ...{ lang, path },
      wire: (real) => ({
        call: (...x) => (down ? Promise.reject(new Offline()) : real.call(...x)),
      }),
    });
    await off.title(off.w.no.offline);
    down = false;
    await off.press(off.w.lead.again);
    await off.sees(off.w.final.finalsShut);
  });
});

it("files that were taken off make room, and only those", async () => {
  const s = await stage("empty");
  const { id } = await ready(s);
  const v = visit(s.server, { lang: "en", as: F, path: `/next/deliveries/${id}` });
  const d = v.w.delivery;
  await v.press(`${d.takeOff}, The morning jar`);
  await v.sees(d.aside(1, "0 MB"));
  await v.press(d.empties);
  await v.press(d.empties, await v.window(d.emptiesTitle));
  await waitFor(async () => expect(await s.count("from g.delivery_files where file = ''")).toBe(1));
  expect(await s.count("from g.delivery_files where not gone and file <> ''")).toBe(3);
});

it("the producer, an editor and a client have no way to it", async () => {
  const s = await stage("empty");
  await ready(s);
  for (const as of [PEOPLE.editor, PEOPLE.client]) {
    const v = visit(s.server, { lang: "en", as, path: "/next/deliveries" });
    await waitFor(() => expect(location.pathname).toMatch(/^\/next\/?$/));
    expect(screen.queryByRole("link", { name: v.w.delivery.title })).toBeNull();
    v.close();
    await expect(s.server.call(as, "next_deliveries")).rejects.toThrow("not_you");
  }
});

it("reads a file's name for what it is", () => {
  expect(kindOf("a.MP4")?.kind).toBe("video");
  expect(kindOf("a.b.jpeg")?.kind).toBe("ad");
  expect(kindOf("a.pdf")?.kind).toBe("invoice");
  expect(kindOf("a.exe")).toBeNull();
  expect(titleOf("V03_The_morning-jar.mp4")).toBe("V03 The morning jar");
  expect(inOrder([{ name: "V10" }, { name: "V2" }, { name: "V1" }]).map((x) => x.name)).toEqual([
    "V1",
    "V2",
    "V10",
  ]);
  expect(sizeOf(15_000_000, "en")).toBe("14 MB");
  expect(sizeOf(1024 ** 3, "fr")).toBe("1 Go");
  expect(isDelivery(codeFor("Maison Lumière", 10))).toBe(true);
  expect(isDelivery(codeFor("Maison Lumière"))).toBe(false);
});
