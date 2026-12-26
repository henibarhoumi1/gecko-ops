import { useEffect, useRef, useState, type DragEvent, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Window } from "../base/pieces";
import { WORDS, useWords, type Lang } from "../words";
import { codeFor, readName, usualDeposit } from "../offer/address";
import type { Page } from "../offer/links";
import { SendOffer } from "./SendOffer";
import { useNo } from "./no";

const MOST = 25 * 1024 * 1024;

/** Drop the document, and it is a link. Everything the file's name or the last proposal can say is already filled in. */
export function NewOffer({
  onClose,
  still,
  dropped,
  lead,
}: {
  onClose: () => void;
  still?: boolean;
  /** Let go anywhere on the page of proposals. */
  dropped?: File;
  /** Made for somebody on the list: it carries their name, and moves them along by itself. */
  lead?: { id: string; name: string };
}) {
  const { store } = useApp();
  const w = useWords();
  const o = w.offer;
  const no = useNo();
  const home = store.home()!;
  const last = home.offers?.[0];
  const [file, setFile] = useState<File | null>(null);
  const [brand, setBrand] = useState(lead?.name ?? "");
  const [title, setTitle] = useState("");
  const [lang, setLang] = useState<Lang>(last?.lang ?? "fr");
  const [price, setPrice] = useState("");
  const [deposit, setDeposit] = useState<string | null>(null);
  const [pay, setPay] = useState(last?.pay ?? "");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState("");
  const [made, setMade] = useState<{ id: string; press: string } | null>(null);
  const [over, setOver] = useState(false);
  const pick = useRef<HTMLInputElement>(null);

  const cost = Number(price.replace(",", ".")) || 0;
  const first = deposit ?? (cost ? String(usualDeposit(cost)) : "");
  const take = (f?: File) => {
    if (!f) return;
    setBad("");
    if (f.type !== "application/pdf" && !/\.pdf$/i.test(f.name)) return setBad(o.onlyPdf);
    if (f.size > MOST) return setBad(o.tooBig);
    const read = readName(f.name);
    setFile(f);
    setBrand((b) => b || read.brand);
    setTitle((t) => t || read.title);
  };
  useEffect(() => take(dropped), []); // eslint-disable-line react-hooks/exhaustive-deps -- once, as the window opens
  const drop = (e: DragEvent) => {
    e.preventDefault();
    setOver(false);
    take(e.dataTransfer.files[0]);
  };

  async function make(e: FormEvent) {
    e.preventDefault();
    const name = brand.trim();
    const down = Number(first.replace(",", ".")) || 0;
    if (!file) return setBad(o.needsFile);
    if (!name) return setBad(w.newMonth.needsBrand);
    if (down > cost) return setBad(o.tooMuch);
    setBad("");
    const id = crypto.randomUUID();
    // The shelf is public, so its address can't be the proposal's own number.
    const shelf = crypto.randomUUID();
    try {
      setBusy(o.opening);
      const { pictures } = await import("../offer/pdf");
      let pages: Page[];
      try {
        pages = await pictures(file, async (n, of, picture) => {
          setBusy(o.page(n, of));
          await store.wire.put("offers", `${shelf}/${n}`, picture);
        });
      } catch (error) {
        if (error instanceof Error && /^(InvalidPDF|Password)/.test(error.name)) {
          setBusy("");
          return setBad(o.unreadable);
        }
        throw error;
      }
      await store.wire.put("offers", `${shelf}/document.pdf`, file);
      const same = home.brands.find((b) => b.name.toLowerCase() === name.toLowerCase());
      const code = codeFor(name);
      const press = store.press("offer", id, {
        brand: same?.id ?? crypto.randomUUID(),
        brand_name: name,
        code,
        title: title.trim() || WORDS[lang].offer.usualTitle,
        lang,
        file: shelf,
        pages,
        price: cost,
        deposit: down,
        pay: pay.trim(),
        ...(lead && { lead: lead.id }),
      });
      setBusy(w.saved.saving);
      await press.answer;
      setMade({ id, press: press.id });
    } catch (error) {
      setBad(no(error));
    }
    setBusy("");
  }

  const offer = made && store.home()?.offers?.find((x) => x.id === made.id);
  if (offer)
    return (
      <SendOffer
        offer={offer}
        onClose={onClose}
        undo={() => {
          store.press("undo", made.press, { offer: offer.id });
          store.say("undone");
          onClose();
        }}
      />
    );
  return (
    <Window title={o.new} onClose={onClose} still={still}>
      <form
        className="win-in"
        style={{ padding: 0 }}
        onSubmit={(e) => void make(e)}
        onDragOver={(e) => (e.preventDefault(), setOver(true))}
        onDragLeave={() => setOver(false)}
        onDrop={drop}
      >
        <input
          ref={pick}
          type="file"
          accept="application/pdf,.pdf"
          hidden
          aria-label={o.choose}
          onChange={(e) => take(e.target.files?.[0])}
        />
        <button
          type="button"
          className={`dropper${over ? " over" : ""}${file ? " full" : ""}`}
          data-first
          onClick={() => pick.current?.click()}
        >
          <b>{file ? file.name : o.drop}</b>
          <span className="mt">{file ? o.another : o.dropLead}</span>
        </button>
        <Field
          label={w.newMonth.brandName}
          value={brand}
          maxLength={160}
          autoComplete="off"
          onChange={(e) => setBrand(e.target.value)}
        />
        <Field
          label={o.title}
          placeholder={WORDS[lang].offer.usualTitle}
          value={title}
          maxLength={200}
          autoComplete="off"
          onChange={(e) => setTitle(e.target.value)}
        />
        <div className="sh-when" style={{ gridTemplateColumns: "1fr 1fr" }}>
          <Field
            label={o.price}
            inputMode="decimal"
            value={price}
            onChange={(e) => setPrice(e.target.value)}
          />
          <Field
            label={o.deposit}
            inputMode="decimal"
            value={first}
            onChange={(e) => setDeposit(e.target.value)}
          />
        </div>
        <label className="field">
          <span>{o.pay}</span>
          <textarea
            className="input"
            dir="auto"
            rows={3}
            maxLength={2000}
            value={pay}
            placeholder={o.payHint}
            onChange={(e) => setPay(e.target.value)}
          />
        </label>
        <p className="mt" style={{ marginTop: -12 }}>
          {o.payLead}
        </p>
        <Choice
          label={o.lang}
          value={lang}
          onPick={setLang}
          options={[
            { value: "fr", label: w.lang.fr },
            { value: "en", label: w.lang.en },
          ]}
        />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          {busy && (
            <span className="mt" role="status">
              {busy}
            </span>
          )}
          <Button type="submit" look="main" disabled={!!busy}>
            {o.make}
          </Button>
        </div>
      </form>
    </Window>
  );
}
