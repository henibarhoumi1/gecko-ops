import worker from "./index";
import { claude } from "./claude";
import type { Env } from "./types";

const env = { SUPABASE_URL: "https://db.test", SUPABASE_ANON_KEY: "anon" } as unknown as Env;
const KEY = "k".repeat(43);
const say = async (body: unknown, answer: [number, unknown] = [200, {}], key = KEY) => {
  const asked: { url: string; body: Record<string, unknown> }[] = [];
  const ask = (async (url: string, init: RequestInit) => {
    asked.push({ url, body: JSON.parse(String(init.body)) as Record<string, unknown> });
    return Response.json(answer[1], { status: answer[0] });
  }) as unknown as typeof fetch;
  const request = new Request(`https://app.test/api/claude/${key}`, {
    method: "POST",
    body: JSON.stringify(body),
  });
  const res = await claude(request, env, ask);
  const said = await res.text();
  return { status: res.status, body: (said ? JSON.parse(said) : null) as never, asked };
};
const call = (name: string, args = {}) => ({
  jsonrpc: "2.0",
  id: 7,
  method: "tools/call",
  params: { name, arguments: args },
});

describe("Claude's way in", () => {
  it("says hello, and what it can do", async () => {
    const hello = await say({
      ...{ jsonrpc: "2.0", id: 1, method: "initialize" },
      params: { protocolVersion: "2025-03-26" },
    });
    expect(hello.body).toMatchObject({ id: 1, result: { protocolVersion: "2025-03-26" } });
    expect((await say({ jsonrpc: "2.0", method: "notifications/initialized" })).status).toBe(202);
    const { body } = await say({ jsonrpc: "2.0", id: 2, method: "tools/list" });
    const tools = (body as { result: { tools: { name: string; door?: string }[] } }).result.tools;
    expect(tools.map((t) => t.name)).toEqual([
      ...["gecko_today", "gecko_find_leads", "gecko_read_lead", "gecko_save_leads", "gecko_log"],
    ]);
    expect(tools.every((t) => t.door === undefined)).toBe(true);
  });
  it("passes the key and the question on, and the answer back", async () => {
    const { body, asked } = await say(call("gecko_find_leads", { text: "x" }), [
      200,
      { leads: [] },
    ]);
    expect(asked).toEqual([
      {
        url: "https://db.test/rest/v1/rpc/claude_door",
        body: { p_key: KEY, p_what: "find", p_args: { text: "x" } },
      },
    ]);
    expect(body).toMatchObject({ id: 7, result: { content: [{ text: '{"leads":[]}' }] } });
  });
  it("says in words why something wasn't done", async () => {
    const no = [400, { code: "P0001", message: "needs_words" }] as [number, unknown];
    expect((await say(call("gecko_log"), no)).body).toMatchObject({
      result: { isError: true, content: [{ text: expect.stringMatching(/words are missing/) }] },
    });
    expect((await say(call("gecko_send"))).body).toMatchObject({ error: { code: -32602 } });
  });
  it("an old address says so, and a lead that isn't there says that", async () => {
    const no = [400, { code: "P0001", message: "not_found" }] as [number, unknown];
    const text = async (args: object) =>
      JSON.stringify((await say(call("gecko_read_lead", args), no)).body);
    expect(await text({})).toMatch(/isn't the current one/);
    expect(await text({ id: "x" })).toMatch(/no such lead/);
  });
  it("a key that isn't one is no address, and nothing is asked", async () => {
    const { status, asked } = await say(call("gecko_today"), [200, {}], "short");
    expect([status, asked.length]).toEqual([404, 0]);
  });
  it("is behind its own address in the worker", async () => {
    const at = (method: string) =>
      worker.fetch(new Request(`https://app.test/api/claude/${KEY}`, { method }), env);
    expect((await at("GET")).status).toBe(405);
  });
});
