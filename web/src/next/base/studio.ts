/** Gecko's own WhatsApp, the same number as on the website. */
export const WHATSAPP = "21626191555";
export const writeTo = (text: string) =>
  `https://wa.me/${WHATSAPP}?text=${encodeURIComponent(text)}`;
