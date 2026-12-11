import { useQuery } from '@tanstack/react-query';

import { getListSourcesQueryKey, useGetImportRun, useListSourceRuns } from '../../api/generated/admin';
import type { ApiError } from '../../api/http';
import { listSources } from '../../api/pendingClient';
import type { EnvelopeListSourceHealth } from '../../api/pendingSchemas';

// A13's data: the source health (refetched every 30 s while the page is visible), one source's run
// history with its cursor, and one run's detail.

// D7: the list carries `retired_at`, read through pendingClient until B1's T026 (T056 turns this back
// into `useListSources` with the same key and interval).
export function useSources() {
  return useQuery<EnvelopeListSourceHealth, ApiError>({
    queryKey: getListSourcesQueryKey(),
    queryFn: ({ signal }) => listSources(undefined, signal),
    refetchInterval: 30_000,
    refetchIntervalInBackground: false,
  });
}

export function useSourceRuns(name: string | null, cursor: string | null) {
  return useListSourceRuns(name ?? '', { cursor, limit: 20 }, { query: { enabled: name !== null } });
}

export function useImportRun(runId: number | null) {
  return useGetImportRun(runId ?? 0, { query: { enabled: runId !== null, structuralSharing: false } });
}
