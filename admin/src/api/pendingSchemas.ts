// D7's admin responses, hand-written until Lane B1's T026 exports them in ../backend/openapi/admin.json.
// They follow B1's draft of that document (2026-11-19), not only contracts/admin-api.md: every schema
// and type here carries the name Orval gives it, so T056 is mechanical. It runs `pnpm orval`, imports the
// zod schemas below from `./generated/admin.zod` in http.ts (plus `patchBroadcastPresetResponse` for the
// `201` create, which gets no schema of its own), the types from `./generated/admin.schemas` in the
// features, the functions of pendingClient.ts from `./generated/admin`, and deletes both files.
import { z } from 'zod';

import {
  listBroadcastPresetsResponse as d6ListBroadcastPresetsResponse,
  listSourcesResponse as d6ListSourcesResponse,
} from './generated/admin.zod';

const errorBody = z.object({ code: z.string(), message: z.string() });

/** The admin envelope every route answers with, around `data`. */
function envelopeOf<Data extends z.ZodTypeAny>(data: Data) {
  return z.object({
    success: z.boolean(),
    data: z.union([data, z.null()]),
    error: z.union([errorBody, z.null()]),
    meta: z.record(z.string(), z.unknown()),
  });
}

const INT32_MAX = 2147483647;
const count = z.number().min(0).max(INT32_MAX);

// --- Merges (contract admin-api "Merges") ----------------------------------------------------------

const mergeEntity = z.object({ id: z.number(), name: z.string(), logo: z.union([z.string(), z.null()]) });

/** A match whose reference moves. `side` is the survivor's side after a team merge; null for channels. */
const mergeMatch = z.object({
  id: z.number(),
  kickoff_at: z.union([z.string().datetime({}), z.null()]),
  home: z.string(),
  away: z.string(),
  side: z.union([z.enum(['home', 'away']), z.null()]),
});

/** What moves. A team merge leaves `links` and `frequency_changes` at 0; a channel merge, the external ids. */
const mergeCounts = z.object({
  matches: count,
  follows: count,
  aliases_added: count,
  external_ids_moved: count,
  external_ids_dropped: count,
  links: count,
  frequency_changes: count,
});

/** The preview's matches are capped; `counts.matches` is the total. */
const MERGE_PREVIEW_MATCHES_MAX = 200;

/** Read-only. The response's `ETag` is the merge's version: send it as `If-Match` with the commit. */
const mergePreview = z.object({
  survivor: mergeEntity,
  duplicates: z.array(mergeEntity),
  matches: z.array(mergeMatch).max(MERGE_PREVIEW_MATCHES_MAX),
  counts: mergeCounts,
  dropped_external_ids: z.array(z.object({ source: z.string(), external_id: z.string() })),
  /** A reason the commit will refuse: the match would face the survivor against itself. */
  conflicts: z.array(z.object({ code: z.literal('merge_self_match'), match_id: z.number() })),
});

const mergeResult = z.object({
  survivor_id: z.number(),
  merged_ids: z.array(z.number()),
  counts: mergeCounts,
});

export const previewTeamMergeResponse = envelopeOf(mergePreview);
export const previewChannelMergeResponse = envelopeOf(mergePreview);
export const commitTeamMergeResponse = envelopeOf(mergeResult);
export const commitChannelMergeResponse = envelopeOf(mergeResult);

/** The body of a preview and of its commit: the survivor keeps its id; 1–10 duplicates, not the survivor. */
export interface MergeRequest {
  survivor_id: number;
  duplicate_ids: number[];
}

export type MergeEntity = z.infer<typeof mergeEntity>;
export type MergeMatch = z.infer<typeof mergeMatch>;
export type MergeCounts = z.infer<typeof mergeCounts>;
export type MergePreview = z.infer<typeof mergePreview>;
export type MergeResult = z.infer<typeof mergeResult>;
export type EnvelopeMergePreview = z.infer<typeof previewTeamMergeResponse>;
export type EnvelopeMergeResult = z.infer<typeof commitTeamMergeResponse>;

// --- Broadcaster presets (contract admin-api "Broadcaster presets") -------------------------------

const broadcastPreset = d6ListBroadcastPresetsResponse.shape.data.options[0].element.extend({
  /** The item's `ETag` value, sent back as `If-Match` by a rename or a delete. */
  version: z.string(),
});

export const listBroadcastPresetsResponse = envelopeOf(z.array(broadcastPreset));
/** A rename answers with the preset; so does the `201` create, for which Orval emits no schema. */
export const patchBroadcastPresetResponse = envelopeOf(broadcastPreset);
/** A delete answers `200` with the null envelope, as every other admin delete does. */
export const deleteBroadcastPresetResponse = envelopeOf(z.null());

export interface BroadcastPresetCreate {
  /** `Name120`; the server also refuses card-sharing labels. */
  name: string;
  logo_asset_id?: number | null;
}

/** An omitted field is unchanged; a `null` logo clears it. The name can't be cleared. */
export interface BroadcastPresetPatch {
  name?: string | null;
  logo_asset_id?: number | null;
}

export type BroadcastPreset = z.infer<typeof broadcastPreset>;
export type EnvelopeListBroadcastPreset = z.infer<typeof listBroadcastPresetsResponse>;
export type EnvelopeBroadcastPreset = z.infer<typeof patchBroadcastPresetResponse>;
export type EnvelopeNoneType = z.infer<typeof deleteBroadcastPresetResponse>;

// --- Sources (contract admin-api "Sources") -------------------------------------------------------

const sourceHealth = d6ListSourcesResponse.shape.data.options[0].element.extend({
  /** Set by the owner's `retire-source`; such a source never runs again until `unretire-source`. */
  retired_at: z.union([z.string().datetime({}), z.null()]),
});

export const listSourcesResponse = envelopeOf(z.array(sourceHealth));

export type SourceHealth = z.infer<typeof sourceHealth>;
export type EnvelopeListSourceHealth = z.infer<typeof listSourcesResponse>;
