// Changing a line on set (Heni, 6 Dec 2026): what we see and what is said, side by side. The script stays
// as approved; the changes are kept on the reel for the editor and shown in the reader from then on.
import { useState } from "react";
import { Button } from "@/components/Button";
import { t } from "@/lib/i18n";
import type { ReaderLine } from "./model";

export function LineEdit({
  line,
  onSave,
  onCancel,
  dark = false,
}: {
  line: Pick<ReaderLine, "key" | "words" | "see" | "written" | "seeWritten">;
  onSave: (next: { words: string; see: string }) => void;
  onCancel: () => void;
  /** In the black reader rather than on a white page. */
  dark?: boolean;
}) {
  const [see, setSee] = useState(line.see);
  const [words, setWords] = useState(line.words);
  return (
    <form
      className={`line-edit${dark ? " is-dark" : ""}`}
      onSubmit={(e) => {
        e.preventDefault();
        onSave({ words, see });
      }}
    >
      <label className="line-edit-field">
        <span className="rd-k k-see">{t("We see", "On voit")}</span>
        <textarea
          value={see}
          onChange={(e) => setSee(e.target.value)}
          maxLength={600}
          rows={3}
          dir="auto"
        />
      </label>
      <label className="line-edit-field">
        <span className="rd-k k-say">{t("They say", "Ils disent")}</span>
        <textarea
          value={words}
          onChange={(e) => setWords(e.target.value)}
          maxLength={600}
          rows={3}
          dir="auto"
          autoFocus
        />
      </label>
      <p className="line-edit-note small">
        {t(
          "Saved for this shoot: the approved script doesn't change, the editor sees both versions.",
          "Gardé pour ce tournage : le script approuvé ne change pas, le monteur voit les deux versions.",
        )}
      </p>
      <div className="line-edit-actions">
        <Button type="submit">{t("Save the line", "Garder")}</Button>
        <Button variant="secondary" onClick={onCancel}>
          {t("Cancel", "Annuler")}
        </Button>
      </div>
    </form>
  );
}
