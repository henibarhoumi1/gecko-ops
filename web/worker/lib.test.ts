import { attachmentHeader, keepAliveRequest } from "./lib";

it("keeps a file's real name for the browser", () => {
  expect(attachmentHeader('Réel "1".mp4')).toBe(
    `attachment; filename="R_el _1_.mp4"; filename*=UTF-8''R%C3%A9el%20%221%22.mp4`,
  );
});

describe("keepAliveRequest", () => {
  it("asks for an invite that can never match, with the public key", () => {
    const { url, init } = keepAliveRequest("https://abc.supabase.co/", "anon-key");
    expect(url).toBe("https://abc.supabase.co/rest/v1/rpc/peek_client_invite");
    expect(init.method).toBe("POST");
    expect(init.headers).toMatchObject({ apikey: "anon-key", authorization: "Bearer anon-key" });
    // The newer kind of key is refused as a bearer.
    const newer = keepAliveRequest("https://abc.supabase.co", "sb_publishable_x").init.headers;
    expect(newer).toEqual({ apikey: "sb_publishable_x", "content-type": "application/json" });
    const token = JSON.parse(String(init.body)).p_token as string;
    // The database only looks up 64-character hex codes, so this one is refused before any lookup.
    expect(token).not.toMatch(/^[0-9a-f]{64}$/);
  });
});
