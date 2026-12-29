import { Button, Icon, Said } from "../base/pieces";
import { calendarDay, useLang, useWords } from "../words";
import { groupsOf, inOrder, type Sheet, type ThingKind } from "./day";
import { mapOf, useHow, useNameOf, whatsapp } from "./use";

/** Everything somebody needs to know to turn up, on one page. The same one on a phone, on paper, and behind the crew's link. */
export function CallSheet({
  sheet,
  brands,
  office,
}: {
  sheet: Sheet;
  brands: { id: string; name: string }[];
  office?: boolean;
}) {
  const all = useWords();
  const w = all.shoots;
  const lang = useLang();
  const how = useHow();
  const nameOf = useNameOf();
  const brand = (id?: string | null) => brands.find((b) => b.id === id)?.name ?? "";
  const of = (kind: ThingKind) => sheet.things.filter((t) => t.kind === kind);
  const groups = groupsOf(sheet);
  const order = inOrder(groups);
  const got = new Set(sheet.marks.filter((m) => m.state === "got").map((m) => m.shot));
  const map = mapOf(sheet);
  const slots = [...of("slot")].sort((a, b) => a.at!.localeCompare(b.at!));
  const list = (kind: "gear" | "bring") =>
    of(kind).length > 0 && (
      <section>
        <h2 className="h2">{w[kind]}</h2>
        <ul className="cs-list">
          {of(kind).map((t) => (
            <li key={t.id}>
              <Said>{t.text!}</Said>
              {t.brand && <span className="mt"> {brand(t.brand)}</span>}
            </li>
          ))}
        </ul>
      </section>
    );
  return (
    <article className="cs">
      <header>
        <h1 className="h1 big">
          <Said>{sheet.title || brands.map((b) => b.name).join(", ") || w.untitled}</Said>
        </h1>
        <p className="cs-when">
          {calendarDay(sheet.day, lang)}
          {sheet.at && `, ${w.hours(sheet.at, sheet.until ?? "")}`}
        </p>
        {(sheet.place || sheet.address) && (
          <p>
            <Said>{[sheet.place, sheet.address].filter(Boolean).join(", ")}</Said>
          </p>
        )}
        <p className="cs-acts">
          {map && (
            <a className="btn" href={map} target="_blank" rel="noreferrer">
              {w.openMap}
            </a>
          )}
          <Button onClick={() => window.print()}>{w.print}</Button>
        </p>
        {sheet.note && <Said className="sd-lines">{sheet.note}</Said>}
      </header>
      <div className="cs-two">
        {slots.length > 0 && (
          <section>
            <h2 className="h2">{w.slot}</h2>
            <ul className="cs-list">
              {slots.map((t) => (
                <li key={t.id}>
                  <b>{t.at}</b> <Said>{[t.text, brand(t.brand)].filter(Boolean).join(", ")}</Said>
                </li>
              ))}
            </ul>
          </section>
        )}
        {of("who").length > 0 && (
          <section>
            <h2 className="h2">{w.who}</h2>
            <ul className="cs-list">
              {of("who").map((t) => (
                <li key={t.id}>
                  <b>
                    <bdi>{t.name}</bdi>
                  </b>{" "}
                  <span className="mt">{[t.role, t.at].filter(Boolean).join(", ")}</span>
                  {t.phone && (office || t.show) && (
                    <span className="cs-call">
                      <a
                        href={`tel:${t.phone.replace(/[^\d+]/g, "")}`}
                        aria-label={w.call(t.name!)}
                      >
                        {t.phone}
                      </a>
                      <a
                        href={whatsapp(t.phone)}
                        target="_blank"
                        rel="noreferrer"
                        aria-label={w.whatsapp(t.name!)}
                      >
                        WhatsApp
                      </a>
                    </span>
                  )}
                </li>
              ))}
            </ul>
          </section>
        )}
        {list("gear")}
        {list("bring")}
      </div>
      <section>
        <h2 className="h2">
          {w.list}
          <span className="mt">
            {" "}
            {w.progress(order.filter((s) => got.has(s.id)).length, order.length)}
          </span>
        </h2>
        {groups.map((g) => (
          <div key={g.key} className="cs-group">
            {g.key !== "own" && (
              <h3>
                <Said>
                  {g.reel
                    ? g.reel.title.trim() || all.month.untitled
                    : g.extra
                      ? w.extras
                      : g.where || sheet.place || all.write.day.noPlace}
                </Said>
                <span className="mt"> {brand(g.reel?.brand ?? g.brand)}</span>
              </h3>
            )}
            <ol className="sd-list">
              {g.sets
                .flatMap((x) => x.shots)
                .map((s) => (
                  <li key={s.id} className={`sd-shot${got.has(s.id) ? " got" : ""}`}>
                    <span className="sd-n">
                      {got.has(s.id) ? <Icon name="check" /> : order.indexOf(s) + 1}
                    </span>
                    <div className="sd-w">
                      <b>
                        <Said>{nameOf(s)}</Said>
                      </b>
                      {s.lines.map((l) => (
                        <Said key={l.id} className="sd-say">
                          {l.text}
                        </Said>
                      ))}
                      <span className="mt">
                        {[
                          sheet.sort !== "script" && s.reel?.title.trim(),
                          how(s, sheet.sort !== "place"),
                        ]
                          .filter(Boolean)
                          .join(", ")}
                      </span>
                    </div>
                  </li>
                ))}
            </ol>
          </div>
        ))}
      </section>
    </article>
  );
}
