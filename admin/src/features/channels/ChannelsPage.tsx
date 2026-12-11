import { clsx } from 'clsx';
import { useState, type ReactElement } from 'react';

import type { Access, Category, ChannelItem, ListChannelsParams } from '../../api/generated/admin.schemas';
import { DataTable, type DataTableColumn } from '../../components/DataTable/DataTable';
import { FrequencyReadout } from '../../components/FrequencyReadout/FrequencyReadout';
import { Icon } from '../../components/Icon/Icon';
import { focusRing } from '../../components/focus';
import { channels as copy, copyForErrorCode, merge as mergeCopy } from '../../i18n/ar';
import { MergeBulkAction, mergeBlocker } from '../merge/MergeBulkAction';
import { MergeDialog, type MergeCandidate } from '../merge/MergeDialog';
import { ChannelEditor, draftOnAnotherSatellite, type ChannelDraft } from './ChannelEditor';
import { useChannels, useSatelliteOptions } from './queries';

// A8 (admin board "Channels", light): the channel list with its filters, the record drawer, the
// placeholder an importer leaves behind until an editor completes it, and the merge tool for duplicate
// carriages on one satellite (D7, contract admin-screens "Merge tool").

const ALL = '';

type EditorState = { mode: 'create'; seed: ChannelDraft | null } | { mode: 'edit'; id: number };

/**
 * Carriages merge only within one kind and one satellite, the rule the server enforces with
 * `merge_not_duplicates`: the same channel on another satellite is its other carriage, not a duplicate.
 */
export function channelsMergeable(rows: readonly ChannelItem[]): boolean {
  return new Set(rows.map((row) => `${row.kind}|${row.satellite_id ?? ''}`)).size <= 1;
}

/** A carriage as the merge tool's survivor card shows it: the name, its satellite, and its frequency. */
function channelCandidate(row: ChannelItem, satelliteName: string | null): MergeCandidate {
  return {
    id: row.id,
    name: row.name,
    logo: row.logo,
    context: satelliteName,
    detail: (
      <>
        {row.logo ? mergeCopy.hasLogo : mergeCopy.noLogo}
        {' · '}
        {row.frequency ? (
          <bdi dir="ltr" className="font-mono">{`${row.frequency.mhz} ${row.frequency.pol} ${row.frequency.sr}`}</bdi>
        ) : (
          copy.noFrequency
        )}
      </>
    ),
  };
}

export function ChannelsPage(): ReactElement {
  const [query, setQuery] = useState('');
  const [satelliteId, setSatelliteId] = useState(ALL);
  const [category, setCategory] = useState(ALL);
  const [access, setAccess] = useState(ALL);
  const [missingLogo, setMissingLogo] = useState(false);
  const [platformOnly, setPlatformOnly] = useState(false);
  const [shownInMatch, setShownInMatch] = useState(false);
  const [placeholders, setPlaceholders] = useState(false);
  const [editor, setEditor] = useState<EditorState | null>(null);
  // The selection in the order it was made: the first selected row is the default survivor.
  const [selection, setSelection] = useState<readonly string[]>([]);
  const [selectionResetKey, setSelectionResetKey] = useState(0);
  const [merging, setMerging] = useState<readonly MergeCandidate[] | null>(null);

  const params: ListChannelsParams = {
    q: query.trim() === '' ? null : query.trim(),
    satellite_id: satelliteId === ALL ? null : Number(satelliteId),
    category: category === ALL ? null : (category as Category),
    access: access === ALL ? null : (access as Access),
    missing_logo: missingLogo ? true : null,
    kind: platformOnly ? 'platform' : null,
    show_in_match: shownInMatch ? true : null,
    placeholder: placeholders ? true : null,
    limit: 100,
  };
  const { data, isPending, isError, error } = useChannels(params);
  const satellites = useSatelliteOptions();
  const rows = data?.data ?? [];

  const onPlatforms = rows.filter((row) => row.kind === 'platform').length;

  const rowsByKey = new Map(rows.map((row) => [String(row.id), row]));
  const rowsFor = (keys: readonly string[]): ChannelItem[] =>
    keys.flatMap((key) => {
      const row = rowsByKey.get(key);
      return row ? [row] : [];
    });
  const satelliteName = (id: number | null): string | null =>
    id === null ? null : (satellites.find((satellite) => satellite.id === id)?.name_ar ?? null);

  const openMerge = (): void => {
    const chosen = rowsFor(selection);
    if (chosen.length >= 2 && channelsMergeable(chosen)) {
      setMerging(chosen.map((row) => channelCandidate(row, satelliteName(row.satellite_id))));
    }
  };

  const clearSelection = (): void => {
    setSelection([]);
    setSelectionResetKey((key) => key + 1);
  };

  const columns: readonly DataTableColumn<ChannelItem>[] = [
    {
      id: 'channel',
      header: copy.columns.channel,
      cell: (row) => (
        <span className="flex min-w-0 items-center gap-2">
          <span className="flex size-8 flex-none items-center justify-center rounded-md bg-surface-2 text-text-tertiary">
            {row.logo ? <img src={row.logo} alt="" className="size-6 object-contain" /> : <Icon name="tv" size="sm" />}
          </span>
          <span className="flex min-w-0 flex-col">
            <bdi dir="ltr" className="text-label truncate text-start font-semibold text-text-primary">
              {row.name}
            </bdi>
            {row.display_name ? (
              <bdi dir="ltr" className="text-micro truncate text-start text-text-tertiary">
                {row.display_name}
              </bdi>
            ) : null}
          </span>
          {row.placeholder_source ? (
            <span className="text-micro flex-none rounded-xs bg-postponed-container px-2 py-1 font-semibold text-postponed">
              {copy.needsCompletion}
            </span>
          ) : null}
        </span>
      ),
      sortValue: (row) => row.name,
    },
    {
      id: 'frequency',
      header: copy.columns.frequency,
      cell: (row) =>
        row.frequency ? (
          <FrequencyReadout frequency={row.frequency} />
        ) : (
          <span className="text-caption text-text-tertiary">{copy.noFrequency}</span>
        ),
    },
    {
      id: 'access',
      header: copy.columns.access,
      cell: (row) =>
        row.access === 'encrypted' ? (
          <span className="text-micro inline-flex items-center gap-1 rounded-xs bg-surface-2 px-2 py-1 text-text-secondary">
            <Icon name="lock" size="sm" />
            <bdi dir="ltr">{row.provider ?? copy.encrypted}</bdi>
          </span>
        ) : (
          <span className="text-micro inline-flex items-center gap-1 rounded-xs bg-free-container px-2 py-1 text-free">
            <Icon name="unlock" size="sm" />
            {copy.free}
          </span>
        ),
    },
    {
      id: 'category',
      header: copy.columns.category,
      cell: (row) => (
        <span className="text-caption text-text-secondary">
          {row.category === 'entertainment' ? copy.entertainment : row.category === 'sports' ? copy.sports : '—'}
        </span>
      ),
    },
    {
      id: 'inMatch',
      header: copy.columns.inMatch,
      cell: (row) =>
        row.show_in_match ? (
          <span className="inline-flex size-5 items-center justify-center rounded-pill bg-free-container text-free">
            <Icon name="check" size="sm" label={copy.columns.inMatch} />
          </span>
        ) : (
          <span className="text-caption text-text-tertiary">—</span>
        ),
    },
  ];

  function toggle(setter: (value: boolean) => void, current: boolean): void {
    setter(!current);
  }

  return (
    <div className="flex min-w-0 flex-1 flex-col gap-4">
      <div className="flex flex-wrap items-end gap-3">
        <div className="min-w-0">
          <h1 className="heading-1 text-text-primary">{copy.title}</h1>
          <p className="text-caption text-text-secondary">
            {copy.subtitle(rows.length, rows.length - onPlatforms, onPlatforms)}
          </p>
        </div>
        <span className="flex-1" />
        <button
          type="button"
          onClick={() => setEditor({ mode: 'create', seed: null })}
          className={clsx(
            'text-label inline-flex h-12 items-center gap-2 rounded-lg bg-accent px-3 font-semibold text-on-accent',
            focusRing,
          )}
        >
          <Icon name="plus" size="sm" />
          {copy.add}
        </button>
      </div>

      <div className="flex flex-wrap items-center gap-2">
        <label className="flex h-8 min-w-0 items-center gap-2 rounded-lg bg-surface-1 px-3 ring-1 ring-inset ring-divider">
          <Icon name="search" size="md" className="text-text-tertiary" />
          <input
            type="search"
            aria-label={copy.search}
            placeholder={copy.search}
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            className="text-caption min-w-0 flex-1 bg-transparent text-text-primary outline-none placeholder:text-text-tertiary"
          />
        </label>

        <select
          aria-label={copy.satelliteFilter}
          value={satelliteId}
          onChange={(event) => setSatelliteId(event.target.value)}
          className="text-caption h-8 rounded-md bg-surface-1 px-2 text-text-primary ring-1 ring-inset ring-divider"
        >
          <option value={ALL}>{`${copy.satelliteFilter}: ${copy.all}`}</option>
          {satellites.map((satellite) => (
            <option key={satellite.id} value={satellite.id}>
              {satellite.name_ar}
            </option>
          ))}
        </select>

        <select
          aria-label={copy.categoryFilter}
          value={category}
          onChange={(event) => setCategory(event.target.value)}
          className="text-caption h-8 rounded-md bg-surface-1 px-2 text-text-primary ring-1 ring-inset ring-divider"
        >
          <option value={ALL}>{`${copy.categoryFilter}: ${copy.all}`}</option>
          <option value="sports">{copy.sports}</option>
          <option value="entertainment">{copy.entertainment}</option>
        </select>

        <select
          aria-label={copy.accessFilter}
          value={access}
          onChange={(event) => setAccess(event.target.value)}
          className="text-caption h-8 rounded-md bg-surface-1 px-2 text-text-primary ring-1 ring-inset ring-divider"
        >
          <option value={ALL}>{`${copy.accessFilter}: ${copy.all}`}</option>
          <option value="free">{copy.free}</option>
          <option value="encrypted">{copy.encrypted}</option>
        </select>

        {(
          [
            { label: copy.missingLogoOnly, icon: 'image', value: missingLogo, set: () => toggle(setMissingLogo, missingLogo) },
            { label: copy.platformOnly, icon: 'globe', value: platformOnly, set: () => toggle(setPlatformOnly, platformOnly) },
            { label: copy.shownInMatch, icon: 'eye', value: shownInMatch, set: () => toggle(setShownInMatch, shownInMatch) },
            { label: copy.placeholderOnly, icon: 'alert', value: placeholders, set: () => toggle(setPlaceholders, placeholders) },
          ] as const
        ).map((filter) => (
          <button
            key={filter.label}
            type="button"
            aria-pressed={filter.value}
            onClick={filter.set}
            className={clsx(
              'text-caption inline-flex h-8 items-center gap-2 rounded-md px-3 font-semibold ring-1 ring-inset',
              filter.value ? 'bg-accent-container text-accent-text ring-accent' : 'bg-surface-1 text-text-secondary ring-divider',
              focusRing,
            )}
          >
            <Icon name={filter.icon} size="sm" />
            {filter.label}
          </button>
        ))}
      </div>

      <div className="flex min-w-0 items-start gap-4">
        <div className="min-w-0 flex-1 overflow-x-auto rounded-xl bg-surface-1 ring-1 ring-inset ring-divider">
          <DataTable
            label={copy.title}
            columns={columns}
            rows={rows}
            rowKey={(row) => String(row.id)}
            rowLabel={(row) => row.name}
            selectable
            onSelectionChange={setSelection}
            selectionResetKey={selectionResetKey}
            bulkActions={(keys) => (
              <MergeBulkAction
                count={keys.length}
                blocker={mergeBlocker(keys.length, channelsMergeable(rowsFor(keys)) ? null : mergeCopy.channelsDiffer)}
                onMerge={openMerge}
              />
            )}
            rowState={(row) => (row.placeholder_source ? { warning: copy.needsCompletion } : {})}
            rowActions={(row) => (
              <>
                <button
                  type="button"
                  aria-label={copy.editNamed(row.name)}
                  onClick={() => setEditor({ mode: 'edit', id: row.id })}
                  className={`inline-flex size-8 items-center justify-center rounded-sm text-text-secondary hover:bg-surface-3 ${focusRing}`}
                >
                  <Icon name="edit" size="sm" />
                </button>
                <button
                  type="button"
                  aria-label={copy.addOnAnotherNamed(row.name)}
                  onClick={() => setEditor({ mode: 'create', seed: draftOnAnotherSatellite(row) })}
                  className={`inline-flex size-8 items-center justify-center rounded-sm text-text-secondary hover:bg-surface-3 ${focusRing}`}
                >
                  <Icon name="upload" size="sm" />
                </button>
              </>
            )}
            onEdit={(row) => setEditor({ mode: 'edit', id: row.id })}
            loading={isPending}
            emptyMessage={isError ? copyForErrorCode(error?.code ?? '') : copy.editor.empty}
          />
        </div>

        {merging !== null ? (
          <MergeDialog
            key={merging.map((candidate) => candidate.id).join('-')}
            entity="channels"
            candidates={merging}
            onClose={() => setMerging(null)}
            onMerged={clearSelection}
          />
        ) : null}
      </div>

      <ChannelEditor
        channelId={editor?.mode === 'edit' ? editor.id : null}
        open={editor?.mode === 'edit'}
        onClose={() => setEditor(null)}
      />
      <ChannelEditor
        channelId={null}
        seed={editor?.mode === 'create' ? editor.seed : null}
        open={editor?.mode === 'create'}
        onClose={() => setEditor(null)}
      />
    </div>
  );
}
