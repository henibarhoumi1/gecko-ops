import type { Home } from "../data/types";
import { between, here } from "../day/day";
import { isLate, movesOf, type Money } from "./money";
import type { Tasks } from "./tasks";

export interface Nudge {
  /** The same one, whoever looks. It is what is written down once it went. */
  key: string;
  kind: "reels" | "offer" | "pay";
  brand: string;
  name: string;
  who?: string;
  phone?: string;
  days: number;
  n?: number;
  label?: string;
  amount?: number;
  offer?: string;
  code?: string;
  seen?: boolean;
}
const daysSince = (at: string) => Math.floor((Date.now() - +new Date(at)) / 864e5);

/** Whoever hasn't answered for some days, the longest first. Somebody written to stays quiet for as many more. */
export function nudgesOf(home: Home, tasks?: Tasks, money?: Money): Nudge[] {
  if (!home.reach || !tasks) return [];
  // After how many days without an answer somebody hears from us.
  const patience = home.settings?.patience ?? 2;
  const all: Nudge[] = [];
  const of = (brand: string) => ({
    ...{ brand, name: home.brands.find((b) => b.id === brand)?.name ?? "" },
    ...{ who: home.reach?.[brand]?.who, phone: home.reach?.[brand]?.phone },
  });
  for (const m of home.months) {
    const theirs = m.reels.filter((r) => r.turn === "client");
    const days = Math.max(0, ...theirs.map((r) => daysSince(r.since)));
    if (days >= patience)
      all.push({ key: `reels ${m.id}`, kind: "reels", ...of(m.brand), days, n: theirs.length });
  }
  for (const o of home.offers ?? []) {
    const days = daysSince(o.seen_at ?? o.at);
    if (!o.yes_at && !o.closed && !o.paid_at && days >= patience)
      all.push({
        ...{ key: `offer ${o.id}`, kind: "offer", ...of(o.brand), name: o.name, days },
        ...{ offer: o.id, code: o.code, seen: o.seen > 0 },
      });
  }
  for (const x of money ? movesOf(money) : [])
    if (x.dir === "in" && x.brand && isLate(x, money!.today)) {
      const days = between(x.day, money!.today);
      if (days >= patience)
        all.push({
          ...{ key: `pay ${x.id}`, kind: "pay", ...of(x.brand), days },
          ...{ label: x.from === "payment" ? undefined : x.label, amount: x.amount },
        });
    }
  const told = new Set(
    tasks.items
      .filter((t) => t.nudge && t.done && between(t.done, here()) < patience)
      .map((t) => t.nudge),
  );
  return all.filter((x) => !told.has(x.key)).sort((a, b) => b.days - a.days);
}

export type Tongue = "tn" | "fr" | "en";
/** The words, ready to be changed. The link stands alone on its line, so it can be pressed. */
export function nudgeText(x: Nudge, tongue: Tongue, origin: string): string {
  const who = x.who?.trim().split(/\s+/)[0];
  const link = x.kind === "offer" ? `${origin}/for/${x.code}` : `${origin}/next/`;
  const n = x.n ?? 1;
  const dt = `${(x.amount ?? 0).toLocaleString("fr-FR")} DT`;
  const hello = { fr: "Bonjour", en: "Hello", tn: "عسلامة" }[tongue] + (who ? ` ${who}` : "");
  const say = {
    fr: {
      reels: `${n === 1 ? "un reel attend" : `${n} reels attendent`} votre avis ici :\n${link}\nUn mot suffit s'il y a quelque chose à changer.`,
      offer: x.seen
        ? `avez-vous eu le temps de lire notre proposition ? Elle est toujours là :\n${link}\nPour toute question, écrivez-moi ici.`
        : `je vous renvoie notre proposition, au cas où le message se serait perdu :\n${link}`,
      pay: `un petit rappel pour ${x.label ?? "le paiement"}, ${dt}. Tout est sur votre page :\n${link}\nSi c'est déjà fait, oubliez ce message.`,
    },
    en: {
      reels: `${n === 1 ? "one reel is" : `${n} reels are`} waiting for you here:\n${link}\nOne word is enough if something should change.`,
      offer: x.seen
        ? `did you have time to read our proposal? It's still here:\n${link}\nAny question, write to me here.`
        : `here is our proposal again, in case the message got lost:\n${link}`,
      pay: `a small reminder for ${x.label ?? "the payment"}, ${dt}. It's all on your page:\n${link}\nIf it's done already, forget this message.`,
    },
    tn: {
      reels: `${n === 1 ? "فمّا ريل يستنّى" : `فمّا ${n} ريلز يستنّاو`} في رايكم هنا:\n${link}\nكان فمّا حاجة تتبدّل، كلمة برك تكفي.`,
      offer: x.seen
        ? `كان عندكم وقت باش تشوفوا العرض متاعنا؟ مازال هنا:\n${link}\nأيّ سؤال، اكتبلي هنا.`
        : `نعاودلكم نبعث العرض متاعنا، بالكش الميساج ضاع:\n${link}`,
      pay: `تذكير صغير على ${x.label ?? "الخلاص"}، ${dt}. كل شيء في الصفحة متاعكم:\n${link}\nكان خلّصتوا، انساو الميساج هذا.`,
    },
  }[tongue][x.kind];
  return `${hello}${tongue === "tn" ? "،" : ","} ${say}`;
}
