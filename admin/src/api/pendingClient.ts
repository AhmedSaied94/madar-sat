// D7's admin calls, with the names and signatures Orval gives them in B1's draft of the contract (see
// pendingSchemas.ts), until Lane B1's T026 lands it. T056 changes each caller's import from this file to
// `./generated/admin` and deletes it. Every call goes through `adminHttp`, so its response is parsed by
// the schema http.ts registers, and `If-Match` travels in `options.headers` as it does for every other write.
import { adminHttp } from './http';
import type {
  BroadcastPresetCreate,
  BroadcastPresetPatch,
  EnvelopeBroadcastPreset,
  EnvelopeListBroadcastPreset,
  EnvelopeListSourceHealth,
  EnvelopeMergePreview,
  EnvelopeMergeResult,
  EnvelopeNoneType,
  MergeRequest,
} from './pendingSchemas';

type SecondParameter<T extends (...args: never) => unknown> = Parameters<T>[1];
type Options = SecondParameter<typeof adminHttp>;

const json = { 'Content-Type': 'application/json' };

/** Read-only: the server neither locks nor writes. The response `ETag` is the merge's version. */
export const previewTeamMerge = (mergeRequest: MergeRequest, options?: Options, signal?: AbortSignal) =>
  adminHttp<EnvelopeMergePreview>(
    { url: '/admin/api/teams/merge/preview', method: 'POST', headers: json, data: mergeRequest, ...(signal ? { signal } : {}) },
    options,
  );

/** The commit, under the preview's `ETag` as `If-Match`. */
export const commitTeamMerge = (mergeRequest: MergeRequest, options?: Options, signal?: AbortSignal) =>
  adminHttp<EnvelopeMergeResult>(
    { url: '/admin/api/teams/merge', method: 'POST', headers: json, data: mergeRequest, ...(signal ? { signal } : {}) },
    options,
  );

export const previewChannelMerge = (mergeRequest: MergeRequest, options?: Options, signal?: AbortSignal) =>
  adminHttp<EnvelopeMergePreview>(
    { url: '/admin/api/channels/merge/preview', method: 'POST', headers: json, data: mergeRequest, ...(signal ? { signal } : {}) },
    options,
  );

export const commitChannelMerge = (mergeRequest: MergeRequest, options?: Options, signal?: AbortSignal) =>
  adminHttp<EnvelopeMergeResult>(
    { url: '/admin/api/channels/merge', method: 'POST', headers: json, data: mergeRequest, ...(signal ? { signal } : {}) },
    options,
  );

export const listBroadcastPresets = (options?: Options, signal?: AbortSignal) =>
  adminHttp<EnvelopeListBroadcastPreset>({ url: '/admin/api/broadcast-presets', method: 'GET', ...(signal ? { signal } : {}) }, options);

export const createBroadcastPreset = (broadcastPresetCreate: BroadcastPresetCreate, options?: Options, signal?: AbortSignal) =>
  adminHttp<EnvelopeBroadcastPreset>(
    { url: '/admin/api/broadcast-presets', method: 'POST', headers: json, data: broadcastPresetCreate, ...(signal ? { signal } : {}) },
    options,
  );

export const patchBroadcastPreset = (presetId: number, broadcastPresetPatch: BroadcastPresetPatch, options?: Options) =>
  adminHttp<EnvelopeBroadcastPreset>(
    { url: `/admin/api/broadcast-presets/${presetId}`, method: 'PATCH', headers: json, data: broadcastPresetPatch },
    options,
  );

export const deleteBroadcastPreset = (presetId: number, options?: Options) =>
  adminHttp<EnvelopeNoneType>({ url: `/admin/api/broadcast-presets/${presetId}`, method: 'DELETE' }, options);

/** A13's list, with D7's `retired_at` on each source. */
export const listSources = (options?: Options, signal?: AbortSignal) =>
  adminHttp<EnvelopeListSourceHealth>({ url: '/admin/api/sources', method: 'GET', ...(signal ? { signal } : {}) }, options);
