import { useQueryClient } from '@tanstack/react-query';

import {
  getListBroadcastPresetsQueryKey,
  getListHiddenChannelNamesQueryKey,
  useListBroadcastPresets,
  useListHiddenChannelNames,
} from '../../api/generated/admin';

// A11's data, over the Orval hooks. The presets are the same cache entry as A4's quick choices, and each
// carries its `version` (D7), which a rename or a delete sends as `If-Match`.

export function usePresets() {
  return useListBroadcastPresets();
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
