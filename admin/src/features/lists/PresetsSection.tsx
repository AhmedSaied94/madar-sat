import { useState, type ReactElement } from 'react';

import { ApiError, NETWORK_ERROR } from '../../api/http';
import { createBroadcastPreset, deleteBroadcastPreset, patchBroadcastPreset } from '../../api/generated/admin';
import type { BroadcastPreset, BroadcastPresetCreate, BroadcastPresetPatch } from '../../api/generated/admin.schemas';
import { Button } from '../../components/Button/Button';
import { ConfirmDialog } from '../../components/ConfirmDialog/ConfirmDialog';
import { Icon } from '../../components/Icon/Icon';
import { useToast } from '../../components/Toast/Toast';
import { focusRing } from '../../components/focus';
import { copyForErrorCode, lists, toast as toastCopy } from '../../i18n/ar';
import { ListEmpty, ListError, ListSection, ListSkeleton } from './ListSection';
import { PresetForm, emptyPresetDraft, type PresetDraft } from './PresetForm';
import { usePresets, useRefreshLists } from './queries';

// A11's broadcaster presets (contract admin-screens "A11 Lists"): the quick choices A4's «يعرض على»
// offers. Add and rename in a small form; delete after a destructive confirmation with no phrase. A
// rename or delete is sent under the item's `version`, so a stale copy is refused, never overwritten.
// No reordering: presets have no order column (research R7).

const copy = lists.presets;

/**
 * A rename and a delete hold the id only: the version is read from the list when the write is sent, so
 * after a refusal re-reads the list, the next try carries the new version, never the stale one.
 */
type Editing = { mode: 'add' } | { mode: 'rename'; id: number };

const draftOf = (preset: BroadcastPreset): PresetDraft => ({
  name: preset.name,
  logoAssetId: preset.logo_asset_id,
  logoUrl: preset.logo,
});

/** A create carries the logo only when one was uploaded. */
export function presetCreate(draft: PresetDraft): BroadcastPresetCreate {
  const name = draft.name.trim();
  return draft.logoAssetId === null ? { name } : { name, logo_asset_id: draft.logoAssetId };
}

/** A rename sends only what changed. */
export function presetPatch(draft: PresetDraft, original: PresetDraft): BroadcastPresetPatch {
  const patch: BroadcastPresetPatch = {};
  if (draft.name.trim() !== original.name) patch.name = draft.name.trim();
  if (draft.logoAssetId !== original.logoAssetId) patch.logo_asset_id = draft.logoAssetId;
  return patch;
}

function PresetRow({
  preset,
  onRename,
  onDelete,
}: {
  preset: BroadcastPreset;
  onRename: () => void;
  onDelete: () => void;
}): ReactElement {
  return (
    <li className="group flex h-12 items-center gap-3 rounded-lg bg-bg px-3 ring-1 ring-inset ring-divider">
      <span className="flex size-8 flex-none items-center justify-center overflow-hidden rounded-md bg-surface-2 text-text-tertiary">
        {preset.logo ? <img src={preset.logo} alt="" className="size-6 object-contain" /> : <Icon name="tv" size="md" />}
      </span>
      <span className="text-label min-w-0 flex-1 truncate font-semibold text-text-primary">
        <bdi>{preset.name}</bdi>
      </span>
      <button
        type="button"
        aria-label={copy.edit(preset.name)}
        onClick={onRename}
        className={`inline-flex size-8 items-center justify-center rounded-sm text-text-secondary hover:bg-surface-3 ${focusRing}`}
      >
        <Icon name="edit" size="md" />
      </button>
      <button
        type="button"
        aria-label={copy.remove(preset.name)}
        onClick={onDelete}
        className={`inline-flex size-8 items-center justify-center rounded-sm text-text-secondary hover:bg-error-container hover:text-error ${focusRing}`}
      >
        <Icon name="trash" size="md" />
      </button>
    </li>
  );
}

export function PresetsSection(): ReactElement {
  const { data, isPending, isError, error, refetch } = usePresets();
  const refresh = useRefreshLists();
  const toast = useToast();
  const [editing, setEditing] = useState<Editing | null>(null);
  const [deletingId, setDeletingId] = useState<number | null>(null);
  const [removing, setRemoving] = useState(false);

  const presets = data?.data ?? [];
  const deleting = presets.find((preset) => preset.id === deletingId) ?? null;

  /** Saves the form; a stale version re-reads the list, so the next try starts from the new one. */
  async function save(draft: PresetDraft): Promise<void> {
    try {
      if (editing?.mode === 'rename') {
        const current = presets.find((preset) => preset.id === editing.id);
        if (current === undefined) throw new ApiError('broadcast_preset_not_found', 404);
        const patch = presetPatch(draft, draftOf(current));
        if (Object.keys(patch).length > 0) {
          await patchBroadcastPreset(current.id, patch, { headers: { 'If-Match': current.version } });
        }
      } else {
        await createBroadcastPreset(presetCreate(draft));
      }
    } catch (failure) {
      if (failure instanceof ApiError && (failure.code === 'edit_conflict' || failure.code === 'broadcast_preset_not_found')) {
        await refresh.presets();
      }
      throw failure;
    }
    setEditing(null);
    toast.show({ kind: 'success', title: toastCopy.saved });
    await refresh.presets();
  }

  async function confirmDelete(): Promise<void> {
    if (deleting === null) return;
    setRemoving(true);
    try {
      await deleteBroadcastPreset(deleting.id, { headers: { 'If-Match': deleting.version } });
      toast.show({ kind: 'success', title: copy.deleted });
      setDeletingId(null);
    } catch (failure) {
      const code = failure instanceof ApiError ? failure.code : NETWORK_ERROR;
      toast.show({ kind: 'error', title: toastCopy.saveFailed, description: copyForErrorCode(code) });
      // Gone already: there is nothing left to confirm. Otherwise the dialog stays, and the re-read
      // below gives the next try the current version.
      if (code === 'broadcast_preset_not_found') setDeletingId(null);
    } finally {
      setRemoving(false);
      await refresh.presets();
    }
  }

  return (
    <ListSection
      title={copy.title}
      count={data ? presets.length : null}
      action={
        <Button variant="secondary" size="xs" onClick={() => setEditing({ mode: 'add' })} disabled={editing?.mode === 'add'}>
          <Icon name="plus" size="sm" />
          {copy.add}
        </Button>
      }
    >
      <p className="text-caption text-text-tertiary">{copy.hint}</p>

      {editing?.mode === 'add' ? (
        <PresetForm initial={emptyPresetDraft()} onSubmit={save} onCancel={() => setEditing(null)} />
      ) : null}

      {isPending ? (
        <ListSkeleton />
      ) : isError ? (
        <ListError code={error.code} onRetry={() => void refetch()} />
      ) : presets.length === 0 && editing === null ? (
        <ListEmpty title={copy.empty} body={copy.emptyBody} />
      ) : (
        <ul aria-label={copy.title} className="flex flex-col gap-2">
          {presets.map((preset) =>
            editing?.mode === 'rename' && editing.id === preset.id ? (
              <li key={preset.id}>
                <PresetForm initial={draftOf(preset)} onSubmit={save} onCancel={() => setEditing(null)} />
              </li>
            ) : (
              <PresetRow
                key={preset.id}
                preset={preset}
                onRename={() => setEditing({ mode: 'rename', id: preset.id })}
                onDelete={() => setDeletingId(preset.id)}
              />
            ),
          )}
        </ul>
      )}

      <ConfirmDialog
        open={deleting !== null}
        title={deleting ? copy.deleteTitle(deleting.name) : ''}
        body={copy.deleteBody}
        confirmLabel={copy.deleteConfirm}
        destructive
        loading={removing}
        onConfirm={() => void confirmDelete()}
        onCancel={() => setDeletingId(null)}
      />
    </ListSection>
  );
}
