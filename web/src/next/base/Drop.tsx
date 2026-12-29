import { useRef, useState } from "react";

/** A place to drop files, or to press and choose them. */
export function Drop({
  label,
  lead,
  input,
  accept,
  many,
  full,
  onFiles,
}: {
  label: string;
  lead?: string;
  /** What the hidden file field is called. */
  input: string;
  accept: string;
  many?: boolean;
  full?: boolean;
  onFiles: (files: File[]) => void;
}) {
  const pick = useRef<HTMLInputElement>(null);
  const [over, setOver] = useState(false);
  return (
    <div
      className="drop-in"
      onDragOver={(e) => (e.preventDefault(), setOver(true))}
      onDragLeave={() => setOver(false)}
      onDrop={(e) => {
        e.preventDefault();
        setOver(false);
        const files = [...e.dataTransfer.files];
        if (files.length) onFiles(many ? files : files.slice(0, 1));
      }}
    >
      <input
        ref={pick}
        type="file"
        accept={accept}
        multiple={many}
        hidden
        aria-label={input}
        onChange={(e) => {
          const files = [...(e.target.files ?? [])];
          e.target.value = "";
          if (files.length) onFiles(files);
        }}
      />
      <button
        type="button"
        className={`dropper${over ? " over" : ""}${full ? " has" : ""}`}
        onClick={() => pick.current?.click()}
      >
        <b>{label}</b>
        {lead && <span className="mt">{lead}</span>}
      </button>
    </div>
  );
}
