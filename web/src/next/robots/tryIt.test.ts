import { studioLife } from "../lab/life";
import { PEOPLE, stage } from "./kit";

it("the made-up studio fills itself to the end", { timeout: 60_000 }, async () => {
  const s = await stage("full");
  HTMLCanvasElement.prototype.getContext = (() => ({ fillRect() {}, fillText() {} })) as never;
  HTMLCanvasElement.prototype.toDataURL = () => "data:image/jpeg;base64,AA==";
  const before = await s.doing.month(s.brand, "2026-12");
  await studioLife(s.server, { brand: s.brand, month: s.month, before });
  expect(await s.count("from g.reels where step = 'live'")).toBe(2);
  const leads = (await s.server.call(PEOPLE.founder, "next_web", {})) as { came: number };
  expect(leads.came).toBe(1);
});
