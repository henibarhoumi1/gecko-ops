// The rest of a made-up studio, for the try-it mode: enough on every page to see how it stands. Long names and Arabic on purpose.
import { here, plus } from "../day/day";
import { PEOPLE, doing } from "./people";
import type { LabServer } from "./server";

const F = PEOPLE.founder;
const id = () => crypto.randomUUID();
/** A drawing in place of a photo: nobody real is in here. */
const face = (ground: string, letter: string) => {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 96;
  const at = canvas.getContext("2d")!;
  at.fillStyle = ground;
  at.fillRect(0, 0, 96, 96);
  at.fillStyle = "#0b0b0c";
  at.font = "600 44px sans-serif";
  at.textAlign = "center";
  at.fillText(letter, 48, 64);
  return canvas.toDataURL("image/jpeg", 0.8);
};

export async function studioLife(
  s: LabServer,
  at: { brand: string; month: string; before?: string },
) {
  const d = doing(s);
  const item = async (kind: string, data: object) => {
    const x = id();
    await d.press(F, "item", x, { kind, ...data });
    return x;
  };
  // Two more brands, with something to film each.
  const sable = await d.brand("Atelier Sable, céramique et art de la table", "2027-01");
  const zitoun = await d.brand("مقهى الزيتونة", "2027-01");
  const film = await d.reel(
    at.month,
    [
      ["title", "The jar, opened slowly"],
      ["hook", "Nobody opens it like this."],
      ["see", "The jar on the table, morning light from the left"],
      ["say", "On l’ouvre une fois par jour, jamais plus."],
      ["see", "Two fingers take a little cream"],
      ["say", "نحطّوها بشوية، من غير ما نفركوا"],
      ["screen", "Une fois par jour"],
    ],
    "reel",
    "k",
  );
  const bowl = await d.reel(sable.month, [
    ["title", "The bowl that nobody bought, and why everybody asks for it now"],
    ["see", "Hands on wet clay"],
    ["say", "Regardez le bord."],
    ["see", "The crooked cup on the shelf, alone"],
    ["say", "Il est de travers. C’est pour ça qu’on l’aime."],
  ]);
  const cup = await d.reel(zitoun.month, [
    ["title", "أوّل قهوة"],
    ["see", "Steam over the first cup, the street still empty"],
    ["say", "القهوة الأولى ديما للشارع."],
  ]);
  // The book.
  const lina = await item("person", {
    ...{ name: "Lina, the voice of the morning", role: "Actress and voice", phone: "+000 111" },
    ...{ price: 250, per: "day", rating: 5, city: "La Marsa", tags: ["calm", "morning"] },
    ...{ is: ["model", "actor", "voice"], gender: "woman", age: "25", height: 171 },
    ...{ speaks: ["tunisian", "french"], stand: "ready" },
    ...{ note: "Better before noon.", photo: face("#e9d8c9", "L") },
  });
  const karim = await item("person", {
    ...{ name: "كريم", is: ["crew"], craft: ["camera", "light"], phone: "+000 222" },
    ...{ price: 180, per: "half", rating: 4, city: "Tunis" },
    ...{ busy: [{ from: plus(here(), 2), to: plus(here(), 3), why: "Another shoot" }] },
  });
  await item("person", {
    ...{ name: "Sami", is: ["crew"], craft: ["edit", "motion"], price: 90, per: "item" },
  });
  const people = [
    { name: "Yassine", is: ["actor"], gender: "man", age: "35", price: 300, per: "day" },
    { name: "Rania", is: ["model", "ugc"], gender: "woman", age: "18", reach: 18400 },
    { name: "أمين بن يوسف", is: ["ugc"], gender: "man", age: "25", reach: 5200, price: 120 },
    { name: "Marie-Hélène de la Rochefoucauld Ben Abdallah", is: ["host"], city: "Sousse" },
    { name: "Somebody a friend told us about" },
    { name: "Dali", is: ["model"], gender: "man", age: "45", stand: "no" },
  ];
  for (const x of people) await item("person", x);
  const studio = await item("place", {
    ...{ name: "Studio Bleu", type: "studio", address: "Behind the old port, blue door" },
    ...{ city: "La Goulette", price: 300, per: "half", rating: 4, light: "Sun until eleven" },
    ...{ has: ["daylight", "white", "makeup", "parking"], size: "80 m²", hours: "8 to 20" },
    photo: face("#d5e0ea", "S"),
  });
  await item("place", {
    ...{ name: "A house with a garden", type: "home", city: "Sidi Bou Saïd", price: 450 },
    ...{ per: "day", has: ["garden", "kitchen", "daylight"], rules: "No shoes upstairs." },
  });
  await item("place", { name: "مقهى الميناء", type: "cafe", city: "Bizerte", has: ["sea"] });
  const house = await item("place", { name: "The lens house", type: "rental", phone: "+000 333" });
  await item("gear", { name: "Macro lens", role: "Lens", house, price: 45, per: "day" });
  await item("gear", { name: "Two LED panels", role: "Light", count: 2 });
  await item("ask", {
    who: lina,
    month: at.month,
    words: "She would be the voice of the morning reel.",
  });
  await item("ask", {
    who: studio,
    month: at.month,
    words: "White walls, and the sun comes in from the left.",
  });

  // A shoot of three brands, in five days.
  const day = id();
  await d.press(F, "day", day, {
    ...{ title: "One morning, three brands", day: plus(here(), 5), at: "08:30", until: "14:00" },
    ...{ place: "Studio Bleu", address: "Behind the old port, blue door" },
    note: "Park on the quay.\nCoffee is on us, breakfast at eight.",
  });
  await d.press(F, "day_reels", day, { reels: [film, bowl, cup] });
  for (const t of [
    { kind: "who", name: "Lina, the voice of the morning", role: "Voice", at: "09:30", book: lina },
    { kind: "who", name: "كريم", role: "Camera", phone: "+000 222", show: true, book: karim },
    { kind: "slot", at: "08:30", text: "Light and tests" },
    { kind: "slot", at: "09:00", brand: at.brand },
    { kind: "slot", at: "10:30", brand: sable.brand },
    { kind: "slot", at: "12:00", brand: zitoun.brand, text: "The cups come hot" },
    { kind: "gear", text: "Macro lens", ok: true },
    { kind: "gear", text: "Two LED panels" },
    { kind: "bring", text: "Eleven old jars, empty", brand: at.brand },
    { kind: "bring", text: "كيسان القهوة", brand: zitoun.brand },
    { kind: "shot", what: "broll", text: "The street from the window", nice: true },
    { kind: "shot", what: "photo", text: "The jar alone, for the cover", brand: at.brand },
    { kind: "cost", label: "Studio Bleu", amount: 300 },
    { kind: "cost", label: "كريم", amount: 180 },
    { kind: "cost", label: "Cups", amount: 35.5, brand: zitoun.brand },
  ].map((t, pos) => ({ ...t, pos })))
    await d.press(F, "day_thing", day, { id: id(), ...t });
  await d.press(F, "day_link", day, { code: "tryitcrewlink23456789abc" });

  // The money: a month in two halves, one paid at once, and what goes out.
  await d.press(F, "month_price", at.month, { price: 2999, deposit: 1499.5 });
  await d.press(F, "month_price", sable.month, { price: 1290 });
  await d.press(F, "month_price", zitoun.month, { price: 490 });
  const line = (label: string, amount: number, more: object) =>
    item("line", { dir: "out", label, amount, day: here(), ...more });
  await line("Taxi, with all the lights", 18.5, { cat: "travel", paid: here(), how: "cash" });
  await line("سامي، مونتاج ثلاثة ريلز", 180, {
    cat: "edit",
    month: at.month,
    day: plus(here(), -3),
  });
  await line("Subtitles, one month", 65, { cat: "app", paid: here(), how: "card" });
  await item("doc", {
    ...{ type: "quote", lang: "fr", title: "Un mois de reels", to: "Atelier Sable" },
    ...{ day: here(), until: plus(here(), 14), brand: sable.brand, seller: "GECKO, Tunis" },
    ...{ intro: "Dix reels pour montrer la main, la terre et le feu.", terms: "Moitié, moitié." },
    ...{ inside: "L’écriture, un tournage, le montage.", outside: "Les comédiens." },
    lines: [{ label: "Présence", detail: "10 reels, deux accroches chacun", qty: 1, unit: 2999 }],
    costs: [{ label: "Assistant", amount: 120 }],
  });
  const bill = await item("doc", {
    ...{ type: "invoice", lang: "fr", title: "Le Test", to: "Atelier Sable, céramique" },
    ...{ address: "12, rue du Four\nLa Marsa", day: plus(here(), -20), until: plus(here(), -6) },
    ...{ seller: "GECKO, Tunis", lines: [{ label: "Le Test", detail: "3 reels", unit: 1290 }] },
  });
  await d.press(F, "doc_number", bill);
  // What has to be done, by three people.
  const { rows } = await s.db.query<{ id: string; name: string }>(
    "select id, name from g.people where side = 'gecko'",
  );
  const who = (name: string) => rows.find((p) => p.name === name)?.id;
  const tasks = [
    { title: "Send the sounds of the morning reel", who: who("Sami"), day: plus(here(), -2) },
    { title: "Call the café about the light", day: here(), at: "11:00", brand: zitoun.brand },
    { title: "نبعث الفاتورة", who: who("Nadia"), day: plus(here(), 1), brand: sable.brand },
    { title: "Read last week's numbers", day: plus(here(), 3), every: "week" },
    { title: "Choose a new frame for the office" },
  ];
  for (const t of tasks) await item("task", { who: who("Heni"), ...t });
  // Who a brand is, and one that wrote on the website.
  await d.press(F, "item", at.brand, {
    ...{ kind: "brand", brand: at.brand, who: "Yasmine", phone: "+000 20 111 222" },
    ...{ voice: "Warm, never loud. She speaks like a sister, not like a shop.", city: "La Marsa" },
    ...{ dos: "Morning light, real skin.", donts: "No before and after." },
  });
  await s.db.query(
    "insert into public.leads (id, brand, channel, whatsapp, sector, extra) values ('try-1', 'Four à bois', 'Website', '+000 33 444 555', 'Bakery', $1)",
    [
      JSON.stringify({
        ...{
          source: "website",
          person: "Ines",
          message: "We open in March. Can you film the oven?",
        },
        answers: { goal: "Be known in the area", videos: "Six" },
      }),
    ],
  );
  await s.db.query(
    "insert into public.site_events (kind, count) values ('view', 41), ('wa_click', 2)",
  );
  // Two reels of the month before, online for a while, and what they did.
  if (at.before) {
    const did = async (title: string, days: number, all: object[]) => {
      const reel = await d.reel(at.before!, [
        ["title", title],
        ["hook", "Wait for the end."],
        ["see", "The jar, closed"],
      ]);
      // She read it and said yes, as every reel does before it goes out.
      await d.send(reel);
      await d.press(PEOPLE.client, "yes", reel, {}, "1");
      await s.db.query(
        "update g.reels set step = 'live', stand = 'making', since = now() - make_interval(days => $2) where id = $1",
        [reel, days],
      );
      for (const x of all) await item("result", { brand: at.brand, month: at.before, reel, ...x });
    };
    await did("One drop, and the whole room is quiet", 34, [
      { at: "30", hook: "a", views: 8200, likes: 410, saves: 96, comments: 31, follows: 22 },
      { at: "30", hook: "b", views: 14600, likes: 902, saves: 240, comments: 64, follows: 71 },
    ]);
    await did("قبل النوم، دقيقة وحدة", 9, []);
  }
  return { sable, zitoun, day, lina };
}
