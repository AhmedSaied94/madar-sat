import { useQuery, useQueryClient } from '@tanstack/react-query';

import {
  getListBroadcastPresetsQueryKey,
  getListHiddenChannelNamesQueryKey,
  useListHiddenChannelNames,
} from '../../api/generated/admin';
import type { ApiError } from '../../api/http';
import { listBroadcastPresets } from '../../api/pendingClient';
import type { EnvelopeListBroadcastPreset } from '../../api/pendingSchemas';

// A11's data. The presets carry their `version` (D7), read through pendingClient until B1's T026; the
// key is Orval's, so A4's quick choices and this list stay one cache entry. The hidden names use the
// generated D2 hooks as they are.

export function usePresets() {
  return useQuery<EnvelopeListBroadcastPreset, ApiError>({
    queryKey: getListBroadcastPresetsQueryKey(),
    queryFn: ({ signal }) => listBroadcastPresets(undefined, signal),
    // The version rides on each item, so a re-read must not keep an older object (http.ts `etagOf`).
    structuralSharing: false,
  });
}

export function useHiddenNames() {
  return useListHiddenChannelNames();
}

/**
 * After a write, the list is read again. A4's «يعرض على» reads the same presets entry. The other screens
 * a hidden name changes (A8's and A4's «مخفية دائماً») aren't open beside A11, and every query here has
 * no stale time, so they read the change when they next open.
 */
export function useRefreshLists(): { presets: () => Promise<void>; hidden: () => Promise<void> } {
  const queryClient = useQueryClient();
  return {
    presets: () => queryClient.invalidateQueries({ queryKey: getListBroadcastPresetsQueryKey() }),
    hidden: () => queryClient.invalidateQueries({ queryKey: getListHiddenChannelNamesQueryKey() }),
  };
}
