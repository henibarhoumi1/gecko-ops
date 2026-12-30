import type { LabServer } from "./server";
import { PEOPLE } from "./people";
import { film } from "./film";
import * as files from "./files";

const TITLES = [
  ...["The jar at sunrise", "Three drops", "What oud does to a room", "A shelf, then a ritual"],
  ...[
    "The gift nobody returns",
    "ريحة العيد",
    "Before the guests",
    "Hands",
    "One wick, forty hours",
  ],
  ...["The workshop, 6 am", "Which one are you", "Wax", "A letter to her mother", "Slow evening"],
  ...["The box", "Refill", "Last light"],
];
/** A soft picture, drawn here: nothing real is on it. */
const drawn = (w: number, h: number, hue: number, words: string) => {
  const c = document.createElement("canvas");
  [c.width, c.height] = [w, h];
  const g = c.getContext("2d")!;
  const sky = g.createLinearGradient(0, 0, w * 0.4, h);
  sky.addColorStop(0, `hsl(${hue} 34% 86%)`);
  sky.addColorStop(1, `hsl(${hue + 24} 26% 46%)`);
  g.fillStyle = sky;
  g.fillRect(0, 0, w, h);
  g.fillStyle = `hsl(${hue} 30% 94% / 0.8)`;
  g.beginPath();
  g.ellipse(w * 0.5, h * 0.66, w * 0.24, w * 0.3, 0, 0, 7);
  g.fill();
  g.fillStyle = "#0b0b0c";
  g.font = `500 ${w / 15}px sans-serif`;
  g.textAlign = "center";
  g.fillText(words, w / 2, h * 0.12);
  return new Promise<Blob>((done) => c.toBlob((b) => done(b!), "image/jpeg", 0.8));
};
/** The smallest paper a browser opens. */
const paper = () =>
  new Blob(
    [
      "%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n",
      "2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n",
      "3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 595 842]/Contents 4 0 R",
      "/Resources<</Font<</F 5 0 R>>>>>>endobj\n4 0 obj<</Length 52>>stream\n",
      "BT /F 28 Tf 70 740 Td (A made-up invoice) Tj ET     \nendstream endobj\n",
      "5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\n",
      "trailer<</Root 1 0 R>>\n%%EOF",
    ],
    { type: "application/pdf" },
  );

/** A finished month handed over, for the preview: seventeen videos of one soft colour, an ad, an invoice, and three visits. */
export async function aDelivery(server: LabServer): Promise<void> {
  const id = crypto.randomUUID();
  const by = (name: string, args: Record<string, unknown>) =>
    server.call(PEOPLE.founder, name, args);
  await by("next_delivery_save", {
    p_id: id,
    p_data: {
      ...{ name: "Maison Lumière", code: "maison-lumiere-tryitagain", lang: "en" },
      ...{ due: 750, had: 750, had_on: "2026-11-26" },
      ...{ broll: "https://drive.example/broll", finals: "https://drive.example/final" },
    },
  });
  const add = async (pos: number, kind: string, title: string, file: Blob, still?: Blob) => {
    const p_id = crypto.randomUUID();
    const at = `${p_id}/${kind}`;
    await files.put(`deliveries/${at}`, file);
    if (still) await files.put(`deliveries/${at}-still`, still);
    const [w, h] = kind === "ad" ? [1080, 1350] : [720, 1280];
    await by("next_delivery_file", {
      p_id,
      p_data: {
        ...{ delivery: id, kind, title, file: at, still: still ? `${at}-still` : "" },
        ...{ size: file.size, w, h, seconds: 12, pos },
      },
    });
    return p_id;
  };
  const ids: string[] = [];
  for (const [n, title] of TITLES.entries()) {
    const still = await drawn(360, 640, 20 + n * 19, "(gecko)");
    ids.push(await add(n + 1, "video", title, film(), still));
  }
  await add(18, "ad", "", await drawn(1080, 1350, 258, "Maison Lumière"));
  const paid = await add(19, "invoice", "", paper());

  const IPHONE = { kind: "phone", system: "iOS", browser: "Safari", model: "", w: 390, h: 844 };
  const MAC = { kind: "computer", system: "macOS", browser: "Chrome", model: "", w: 1440, h: 900 };
  const saw = (n: number, sec: number, part: number) => ({ n, sec, part, bad: false });
  const visits: [hoursAgo: number, stay: number, nth: number, device: object, items: object][] = [
    [52, 9, 1, IPHONE, {}],
    [
      ...([27, 412, 2, IPHONE] as const),
      { [ids[0]!]: saw(2, 24, 100), [ids[1]!]: saw(1, 12, 100), [ids[5]!]: saw(1, 4, 33) },
    ],
    [3, 95, 1, MAC, { [ids[0]!]: saw(1, 12, 100), [paid]: saw(1, 0, 0), broll: saw(1, 0, 0) }],
  ];
  for (const [ago, stay, nth, device, items] of visits) {
    const visit = crypto.randomUUID();
    await server.call(null, "delivery_seen", {
      ...{ p_code: "maison-lumiere-tryitagain", p_visit: visit },
      p_data: { stay, nth, device, items },
    });
    const back = `clock_timestamp() - interval '${ago} hours'`;
    await server.db.exec(
      `update g.delivery_visits set at = ${back}, last_at = ${back} + interval '${stay} seconds' where id = '${visit}';
       update g.delivery_looks set first_at = ${back} + interval '20 seconds', last_at = ${back} + interval '20 seconds' where visit_id = '${visit}';`,
    );
  }
}
