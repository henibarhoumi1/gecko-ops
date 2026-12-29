/** The crew's link: "/call/" and letters nobody can guess. */
export const crewIn = (path: string) => /^\/call\/([a-z0-9]{20,40})\/?$/.exec(path)?.[1] ?? null;
