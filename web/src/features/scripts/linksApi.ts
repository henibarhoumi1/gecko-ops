import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useWorkspace } from "@/features/workspace/WorkspaceContext";
import { requireSupabase } from "@/lib/supabase";

/** A document for one reel: a shot list page, a moodboard, a reference video. Team only. */
export interface ScriptLink {
  id: string;
  scriptId: string;
  label: string;
  url: string;
  authorName: string;
  createdAt: string;
}

const key = (workspaceId: string, clientId: string) => ["script-links", workspaceId, clientId];

export function normaliseLinks(data: unknown): ScriptLink[] {
  return (Array.isArray(data) ? data : []).map((v) => {
    const o = (v && typeof v === "object" ? v : {}) as Record<string, unknown>;
    const s = (x: unknown) => (typeof x === "string" ? x : "");
    return {
      id: s(o.id),
      scriptId: s(o.scriptId),
      label: s(o.label),
      url: s(o.url),
      authorName: s(o.authorName),
      createdAt: s(o.createdAt),
    };
  });
}

/** Turns what was pasted into a link the database accepts: a full address, or a page of this app. */
export function tidyUrl(raw: string): string | null {
  const url = raw.trim();
  if (/^https?:\/\/\S+$/i.test(url)) return url;
  if (/^\/[A-Za-z0-9/_?=&.#%-]*$/.test(url)) return url;
  if (/^[\w-]+(\.[\w-]+)+(\/\S*)?$/.test(url)) return `https://${url}`;
  return null;
}

/** Every document of a client's reels, grouped by script. Off until a team screen needs it. */
export function useScriptLinks(clientId: string, enabled = true) {
  const { id: workspaceId } = useWorkspace();
  return useQuery({
    queryKey: key(workspaceId, clientId),
    enabled,
    queryFn: async () => {
      const { data, error } = await requireSupabase().rpc("get_script_links", {
        p_workspace_id: workspaceId,
        p_client_id: clientId,
      });
      if (error) throw error;
      const byScript = new Map<string, ScriptLink[]>();
      for (const link of normaliseLinks(data))
        byScript.set(link.scriptId, [...(byScript.get(link.scriptId) ?? []), link]);
      return byScript;
    },
  });
}

export function useScriptLinkActions(clientId: string) {
  const { id: workspaceId } = useWorkspace();
  const queryClient = useQueryClient();
  const done = () => queryClient.invalidateQueries({ queryKey: key(workspaceId, clientId) });
  return {
    add: useMutation({
      mutationFn: async (input: { scriptId: string; label: string; url: string }) => {
        const { data, error } = await requireSupabase().rpc("add_script_link", {
          p_workspace_id: workspaceId,
          p_client_id: clientId,
          p_script_id: input.scriptId,
          p_label: input.label,
          p_url: input.url,
        });
        if (error) throw error;
        return data as string;
      },
      onSettled: done,
    }),
    remove: useMutation({
      mutationFn: async (id: string) => {
        const { error } = await requireSupabase().rpc("remove_script_link", {
          p_workspace_id: workspaceId,
          p_client_id: clientId,
          p_id: id,
        });
        if (error) throw error;
      },
      onSettled: done,
    }),
  };
}
