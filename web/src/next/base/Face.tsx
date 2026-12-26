/** Somebody's photo, or the first letter of their name. It says nothing by itself: the name stands beside it. */
export function Face({ name, photo, big }: { name: string; photo?: string | null; big?: boolean }) {
  const cls = `face${big ? " big" : ""}`;
  return photo ? (
    <img className={cls} src={photo} alt="" />
  ) : (
    <i className={cls} aria-hidden="true">
      {[...name][0]?.toUpperCase()}
    </i>
  );
}
