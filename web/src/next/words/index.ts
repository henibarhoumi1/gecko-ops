import { useLang, type Lang } from "@/lib/i18n";
import { en, type Words } from "./en";
import { fr } from "./fr";

export type { Words } from "./en";
export { setLang, useLang, type Lang } from "@/lib/i18n";
export const WORDS: Record<Lang, Words> = { en, fr };

export function useWords(): Words {
  return WORDS[useLang()];
}

const LOCALE: Record<Lang, string> = { en: "en-GB", fr: "fr-FR" };
const big = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);

/** "2027-01" is January, with its year only when it's more than half a year away. Any other name stays as it was written. */
export function monthName(name: string, lang: Lang, inSentence = false, now = new Date()): string {
  const m = /^(\d{4})-(0[1-9]|1[0-2])$/.exec(name);
  if (!m) return name;
  const day = new Date(Number(m[1]), Number(m[2]) - 1, 1);
  const away = (day.getFullYear() - now.getFullYear()) * 12 + day.getMonth() - now.getMonth();
  const year = Math.abs(away) > 6 ? "numeric" : undefined;
  const text = new Intl.DateTimeFormat(LOCALE[lang], { month: "long", year }).format(day);
  return inSentence ? text : big(text);
}

/** The next months somebody could open, from this one on. */
export function nextMonths(count: number, now = new Date()): string[] {
  return Array.from({ length: count }, (_, i) => {
    const d = new Date(now.getFullYear(), now.getMonth() + i, 1);
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}`;
  });
}

/** "8 January", "8 janvier". */
export const dayName = (at: string | number, lang: Lang) =>
  new Intl.DateTimeFormat(LOCALE[lang], { day: "numeric", month: "long" }).format(new Date(at));

/** A day from the calendar, "2027-01-20", with its name: it is the same day wherever it is read. */
export function calendarDay(day: string, lang: Lang, inSentence = false): string {
  const [y, m, d] = day.split("-").map(Number) as [number, number, number];
  const text = new Intl.DateTimeFormat(LOCALE[lang], {
    weekday: "long",
    day: "numeric",
    month: "long",
  }).format(new Date(y, m - 1, d));
  return inSentence ? text : big(text);
}

/** "at 10:12" today, "yesterday at 18:20", then the day. Written to sit inside a sentence. */
export function when(at: string | number, lang: Lang, now = new Date()): string {
  const d = new Date(at);
  const time = new Intl.DateTimeFormat(LOCALE[lang], { hour: "2-digit", minute: "2-digit" }).format(
    d,
  );
  const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  const [today, yesterday, on, at_] =
    lang === "fr" ? ["à", "hier à", "le", "à"] : ["at", "yesterday at", "on", "at"];
  if (d.getTime() >= midnight) return `${today} ${time}`;
  const before = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1).getTime();
  if (d.getTime() >= before) return `${yesterday} ${time}`;
  return `${on} ${dayName(at, lang)} ${at_} ${time}`;
}
export const whenBig = (at: string | number, lang: Lang) => big(when(at, lang));

/** The message that carries a client's link. Heni can change every word before it goes. */
export function inviteMessage(lang: Lang, name: string, link: string): string {
  return lang === "fr"
    ? `Bonjour ${name}, votre projet avec Gecko est prêt. Tout se passe sur cette page, sans mot de passe :\n${link}`
    : `Hello ${name}, your project with Gecko is ready. Everything happens on this page, no password needed:\n${link}`;
}

/** The message that carries a proposal. The link stands alone on its line, so it can be pressed. */
export function offerMessage(lang: Lang, name: string, link: string): string {
  return lang === "fr"
    ? `Bonjour, voici notre proposition pour ${name}. Tout est sur cette page, avec la suite si elle vous plaît :\n${link}`
    : `Hello, here is our proposal for ${name}. It's all on this page, with the next steps if you like it:\n${link}`;
}
