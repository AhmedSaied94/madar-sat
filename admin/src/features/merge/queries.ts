import { useQuery, useQueryClient } from '@tanstack/react-query';

import { getListChannelsQueryKey, getListMatchesQueryKey, getListTeamsQueryKey } from '../../api/generated/admin';
import type { ApiError } from '../../api/http';
import { commitChannelMerge, commitTeamMerge, previewChannelMerge, previewTeamMerge } from '../../api/pendingClient';
import type { EnvelopeMergePreview, MergeRequest } from '../../api/pendingSchemas';

// The merge tool's data (contract admin-api "Merges"). The preview is a read-only POST, so it is a query:
// it has loading and error states, and a stale preview is simply fetched again. The commit is called
// from the dialog with the preview's ETag.

/** What the tool merges: A5's teams or A8's channel carriages. */
export type MergeKind = 'teams' | 'channels';

/** Each kind's two routes; the dialog is the same for both. */
export const mergeRoutes = {
  teams: { preview: previewTeamMerge, commit: commitTeamMerge },
  channels: { preview: previewChannelMerge, commit: commitChannelMerge },
} as const satisfies Record<MergeKind, { preview: typeof previewTeamMerge; commit: typeof commitTeamMerge }>;

export function useMergePreview(kind: MergeKind, request: MergeRequest, enabled: boolean) {
  return useQuery<EnvelopeMergePreview, ApiError>({
    queryKey: [`/admin/api/${kind}/merge/preview`, request],
    queryFn: ({ signal }) => mergeRoutes[kind].preview(request, undefined, signal),
    enabled,
    // The merge's ETag rides on the envelope object (http.ts `etagOf`). Structural sharing would hand
    // back the previous object when a re-read body is equal, and with it the previous, stale ETag.
    structuralSharing: false,
    staleTime: 0,
    gcTime: 0,
    refetchOnWindowFocus: false,
  });
}

/**
 * After a merge: the entity's list and every match list that named a duplicate. The keys are prefixes,
 * so every filter is read again; a detail (A4, an editor drawer) has no stale time and reads the
 * survivor again when it next opens.
 */
export function useRefreshAfterMerge(kind: MergeKind): () => Promise<void> {
  const queryClient = useQueryClient();
  return async () => {
    const entityKey = kind === 'teams' ? getListTeamsQueryKey() : getListChannelsQueryKey();
    await Promise.all([
      queryClient.invalidateQueries({ queryKey: entityKey }),
      queryClient.invalidateQueries({ queryKey: getListMatchesQueryKey() }),
    ]);
  };
}
