// Pure helpers for the worker. No Cloudflare APIs here, so they run in the app's unit tests.

export class HttpError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

/** Content-Disposition that keeps the original name, accents included. */
export function attachmentHeader(name: string): string {
  const ascii = name.replace(/[^\x20-\x7e]/g, "_").replace(/["\\]/g, "_");
  return `attachment; filename="${ascii}"; filename*=UTF-8''${encodeURIComponent(name)}`;
}

/** Supabase's older keys go in both headers. The newer ones (sb_…) are refused as a bearer, and go in one. */
export const keyHeaders = (key: string): Record<string, string> =>
  /^sb_/.test(key) ? { apikey: key } : { apikey: key, authorization: `Bearer ${key}` };

/**
 * The daily keep-alive. A free Supabase project pauses after a week with no use, and clients would then see an
 * error. Once a day the worker makes one harmless read with the public key: it asks for an invite with a code
 * that can never match, so the database answers null and nothing is read or changed.
 */
export function keepAliveRequest(
  supabaseUrl: string,
  anonKey: string,
): { url: string; init: RequestInit } {
  return {
    url: `${supabaseUrl.replace(/\/+$/, "")}/rest/v1/rpc/peek_client_invite`,
    init: {
      method: "POST",
      headers: { ...keyHeaders(anonKey), "content-type": "application/json" },
      body: JSON.stringify({ p_token: "keep-alive" }),
    },
  };
}
