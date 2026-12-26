import { useRef, useState } from "react";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { square } from "../base/photo";
import { Bad, Button, Window } from "../base/pieces";
import { useWords } from "../words";
import { useNo } from "./no";

export function Photo({ onClose, still }: { onClose: () => void; still?: boolean }) {
  const { store } = useApp();
  const w = useWords();
  const f = w.face;
  const no = useNo();
  const me = store.home()!.me!;
  const pick = useRef<HTMLInputElement>(null);
  const [bad, setBad] = useState("");
  const save = async (photo: string) => {
    try {
      await store.press("photo", me.id, { photo }).answer;
      await store.refresh();
      if (photo) store.say("photo");
      onClose();
    } catch (e) {
      setBad(no(e));
    }
  };
  const take = async (file?: File) => {
    if (!file) return;
    const photo = await square(file).catch(() => null);
    if (!photo) return setBad(f.notOne);
    await save(photo);
  };
  return (
    <Window title={f.yours} onClose={onClose} still={still}>
      <div className="photo">
        <Face name={me.name} photo={me.photo} big />
        <p className="lead">{f.lead}</p>
      </div>
      <input
        ref={pick}
        type="file"
        accept="image/*"
        hidden
        aria-label={f.pick}
        onChange={(e) => void take(e.target.files?.[0])}
      />
      {bad && <Bad>{bad}</Bad>}
      <div className="win-end">
        {me.photo && (
          <Button look="quiet" onClick={() => void save("")}>
            {f.remove}
          </Button>
        )}
        <Button look="main" data-first onClick={() => pick.current?.click()}>
          {me.photo ? f.change : f.pick}
        </Button>
      </div>
    </Window>
  );
}
