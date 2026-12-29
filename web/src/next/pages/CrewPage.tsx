import { useCallback, useEffect, useState } from "react";
import { Offline } from "../data/wire";
import { useApp } from "../base/context";
import { Button, Stateful, Waiting } from "../base/pieces";
import { CallSheet } from "../shoot/CallSheet";
import type { CrewDay } from "../shoot/day";
import { memo } from "../shoot/use";
import { useLang, useWords, when } from "../words";
import { Alone } from "./App";
import { useTitle } from "./title";

interface Kept {
  day: CrewDay;
  at: number;
}
const kept = (code: string): Kept | undefined => {
  try {
    return JSON.parse(memo.get(`gecko-call-${code}`) ?? "") as Kept;
  } catch {
    return undefined;
  }
};

/** What somebody of the crew opens from WhatsApp: one day, no account. It stays readable without signal. */
export function CrewPage({ code }: { code: string }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.shoots;
  const lang = useLang();
  const [now, setNow] = useState<Kept | "gone" | undefined>(() => kept(code));
  const [off, setOff] = useState(false);
  const look = useCallback(async () => {
    try {
      const day = await store.wire.call<CrewDay | null>("crew_day", { p_code: code });
      setOff(false);
      const copy = day && { day, at: Date.now() };
      setNow(copy ?? "gone");
      memo.set(`gecko-call-${code}`, copy ? JSON.stringify(copy) : "");
    } catch (e) {
      if (!(e instanceof Offline)) store.report(e);
      setOff(true);
    }
  }, [store, code]);
  useEffect(() => {
    const again = () => document.visibilityState !== "hidden" && void look();
    again();
    window.addEventListener("online", again);
    document.addEventListener("visibilitychange", again);
    return () => {
      window.removeEventListener("online", again);
      document.removeEventListener("visibilitychange", again);
    };
  }, [look]);
  const day = typeof now === "object" ? now.day : undefined;
  useTitle(day ? day.title || w.untitled : undefined);
  return (
    <Alone wide>
      {now === "gone" ? (
        <Stateful title={w.goneTitle}>{w.gone}</Stateful>
      ) : day ? (
        <>
          {off && (
            <p className="strip" role="status">
              {w.crewOld(when((now as Kept).at, lang))}
            </p>
          )}
          <CallSheet sheet={day} brands={day.brands} />
        </>
      ) : off ? (
        <Stateful
          title={all.states.offlineTitle}
          act={<Button onClick={() => void look()}>{all.states.again}</Button>}
        >
          {all.states.offline}
        </Stateful>
      ) : (
        <Waiting />
      )}
    </Alone>
  );
}
