import { useState } from "react";
import { Link, Navigate, useParams } from "react-router-dom";
import { Button, Choice, Stateful } from "../base/pieces";
import { NoCopy, Saved } from "../base/Trouble";
import { ThingWindow } from "../studio/Fields";
import { printAs } from "../studio/PaperSheet";
import { ReportSheet } from "../studio/ReportSheet";
import { numbersOf, reportOf, type Results } from "../studio/results";
import { putThing, useList } from "../studio/things";
import { calendarDay, monthName, useLang, useWords, type Lang } from "../words";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** The report of one month, as its client will read it. It is theirs once it is given. */
export function ReportPage() {
  const { month = "" } = useParams();
  const { store, list, copy } = useList<Results>("results");
  const all = useWords();
  const w = all.results;
  const here = useLang();
  const [lang, setLang] = useState<Lang>(here);
  const [writing, setWriting] = useState(false);
  const home = store.home()!;
  const reels = list?.reels.filter((r) => r.month === month) ?? [];
  const brand = home.brands.find((b) => b.id === reels[0]?.brand)?.name ?? "";
  const title = reels[0] ? w.reportOf(brand, monthName(reels[0].month_name, here, true)) : w.report;
  useTitle(title);
  if (!mayRun(home.me)) return <Navigate to="/" replace />;
  const report = list && reportOf(list, month);
  const give = (given: string | null) =>
    putThing(
      store,
      { id: month, kind: "report", was: report, data: { month, given } },
      given ? "reportGiven" : "reportBack",
    );
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <Link to="/results">{w.title}</Link>
          <b>{title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {reels.length > 0 && <Button onClick={() => printAs(title)}>{w.pdf}</Button>}
      </header>
      <main className="page fi-page">
        {!list ? (
          <NoCopy copy={copy} />
        ) : !reels.length ? (
          <Stateful title={w.empty}>{w.lead}</Stateful>
        ) : (
          <div className="fi-desk">
            <div className="fi-form">
              <p className="mt">
                {report?.given ? w.given(calendarDay(report.given, here, true)) : w.sayLead}
              </p>
              <span className="fi-acts">
                <Button onClick={() => setWriting(true)}>{w.say}</Button>
                {report?.given ? (
                  <Button look="quiet" onClick={() => give(null)}>
                    {w.back}
                  </Button>
                ) : (
                  <Button look="main" onClick={() => give(list.today)}>
                    {w.give}
                  </Button>
                )}
              </span>
              <Choice<Lang>
                label={w.language}
                value={lang}
                options={(["fr", "en"] as const).map((x) => ({ value: x, label: all.lang[x] }))}
                onPick={setLang}
              />
              <p>
                <Link to={`/months/${month}`}>{w.toMonth}</Link>
              </p>
            </div>
            <section>
              <ReportSheet
                brand={brand}
                month={reels[0]!.month_name}
                reels={reels}
                results={numbersOf(list)}
                report={report ?? {}}
                lang={lang}
              />
            </section>
          </div>
        )}
      </main>
      {writing && (
        <ThingWindow
          title={w.say}
          kind="report"
          only
          id={month}
          thing={report}
          fields={[
            { k: "words", label: w.words, type: "area", rows: 6 },
            { k: "next", label: w.next, type: "area", rows: 4 },
          ]}
          name="none"
          fixed={() => ({ month })}
          onClose={() => setWriting(false)}
        />
      )}
    </div>
  );
}
