import { clsx } from 'clsx';
import { useEffect, useId, useRef, useState, type ReactElement, type ReactNode } from 'react';

import { ApiError, NETWORK_ERROR, etagOf } from '../../api/http';
import type { MergeResult } from '../../api/generated/admin.schemas';
import { Button } from '../../components/Button/Button';
import { Icon } from '../../components/Icon/Icon';
import { focusRing } from '../../components/focus';
import { copyForErrorCode, merge as copy, toast as toastCopy } from '../../i18n/ar';
import { MergeCountList, MergeSummary } from './MergeSummary';
import { mergeRoutes, useMergePreview, useRefreshAfterMerge, type MergeKind } from './queries';

// The merge tool of A5 and A8 (board "Teams": the panel beside the table; contract admin-screens
// "Merge tool"). 1 · the survivor, the first selected row by default; 2 · the preview of what moves;
// 3 · the typed «دمج», which is the guard because a merge has no undo (research R6). The commit is sent
// under the preview's ETag, so an edit made in between is caught and the preview read again.
// The board draws the typed confirmation inside the panel, so it is here rather than in a modal.

export interface MergeCandidate {
  id: number;
  name: string;
  logo: string | null;
  /** Read after the name: «الأهلي · الدوري القطري». */
  context: string | null;
  /** The card's second line: what tells two same-named records apart. */
  detail: ReactNode;
}

interface MergeDialogProps {
  entity: MergeKind;
  /** The selected rows, in the order they were selected. */
  candidates: readonly MergeCandidate[];
  onClose: () => void;
  onMerged: (result: MergeResult) => void;
}

/** Why the commit was refused, kept on the preview step. */
type Refusal = { kind: 'changed' } | { kind: 'code'; code: string };

/** A record without a logo, as its own table draws it: A5's initial, A8's TV mark. */
function LogoPlaceholder({ kind, name }: { kind: MergeKind; name: string }): ReactElement {
  return kind === 'channels' ? (
    <span data-testid="merge-logo-placeholder-channels" className="text-text-tertiary">
      <Icon name="tv" size="md" />
    </span>
  ) : (
    <span data-testid="merge-logo-placeholder-teams" aria-hidden="true" className="text-label font-semibold text-text-secondary">
      {name.slice(0, 1)}
    </span>
  );
}

function SurvivorCard({
  kind,
  candidate,
  group,
  checked,
  onChoose,
}: {
  kind: MergeKind;
  candidate: MergeCandidate;
  group: string;
  checked: boolean;
  onChoose: () => void;
}): ReactElement {
  return (
    <label
      className={clsx(
        'flex cursor-pointer items-center gap-3 rounded-lg p-3 ring-inset has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-focus-ring',
        checked ? 'bg-accent-container ring-2 ring-accent' : 'bg-bg ring-1 ring-divider hover:bg-surface-2',
      )}
    >
      <input type="radio" name={group} checked={checked} onChange={onChoose} className="sr-only" />
      <span
        aria-hidden="true"
        className={clsx(
          'flex size-5 flex-none items-center justify-center rounded-pill ring-2 ring-inset',
          checked ? 'ring-accent' : 'ring-divider-strong',
        )}
      >
        {checked ? <span className="size-2 rounded-pill bg-accent" /> : null}
      </span>
      <span
        className={clsx(
          'flex size-12 flex-none items-center justify-center overflow-hidden bg-surface-2',
          kind === 'channels' ? 'rounded-md' : 'rounded-pill',
        )}
      >
        {candidate.logo ? (
          <img src={candidate.logo} alt="" className="size-8 object-contain" />
        ) : (
          <LogoPlaceholder kind={kind} name={candidate.name} />
        )}
      </span>
      <span className="flex min-w-0 flex-1 flex-col gap-1">
        <span className="text-label truncate font-semibold text-text-primary">
          <bdi>{candidate.name}</bdi>
          {candidate.context ? ` · ${candidate.context}` : null}
        </span>
        <span className="text-caption truncate text-text-tertiary">{candidate.detail}</span>
      </span>
    </label>
  );
}

/** A refusal in Arabic; `merge_not_duplicates` names the reason for what is being merged. */
function refusalCopy(kind: MergeKind, code: string): string {
  return code === 'merge_not_duplicates' ? copy.notDuplicates[kind] : copyForErrorCode(code);
}

function StepLabel({ id, children }: { id?: string; children: ReactNode }): ReactElement {
  return (
    <span id={id} className="text-caption font-semibold text-text-secondary">
      {children}
    </span>
  );
}

export function MergeDialog({ entity, candidates, onClose, onMerged }: MergeDialogProps): ReactElement {
  const headingId = useId();
  const group = useId();
  const survivorStepId = useId();
  const panelRef = useRef<HTMLElement>(null);
  const [survivorId, setSurvivorId] = useState<number>(candidates[0]?.id ?? 0);
  const [typed, setTyped] = useState('');
  const [refusal, setRefusal] = useState<Refusal | null>(null);
  const [committing, setCommitting] = useState(false);
  const [result, setResult] = useState<MergeResult | null>(null);
  const refreshAfterMerge = useRefreshAfterMerge(entity);

  const request = {
    survivor_id: survivorId,
    duplicate_ids: candidates.map((candidate) => candidate.id).filter((id) => id !== survivorId),
  };
  const preview = useMergePreview(entity, request, result === null);
  const body = preview.data?.data ?? null;
  const mergeEtag = etagOf(preview.data);

  // The panel opens beside the table: focus moves into it, as it would into a drawer.
  useEffect(() => {
    panelRef.current?.focus();
  }, []);

  // Escape inside the panel closes it, except while the commit is in flight.
  const closeOnEscape = useRef({ onClose, committing });
  useEffect(() => {
    closeOnEscape.current = { onClose, committing };
  });
  useEffect(() => {
    const panel = panelRef.current;
    if (!panel) return;
    function onKeyDown(event: KeyboardEvent): void {
      if (event.key === 'Escape' && !closeOnEscape.current.committing) closeOnEscape.current.onClose();
    }
    panel.addEventListener('keydown', onKeyDown);
    return () => panel.removeEventListener('keydown', onKeyDown);
  }, []);

  const chooseSurvivor = (id: number): void => {
    setSurvivorId(id);
    setTyped('');
    setRefusal(null);
  };

  const ready =
    body !== null && mergeEtag !== null && body.conflicts.length === 0 && typed.trim() === copy.phrase && !preview.isFetching;

  async function commit(): Promise<void> {
    if (!ready || mergeEtag === null) return;
    setCommitting(true);
    setRefusal(null);
    try {
      const response = await mergeRoutes[entity].commit(request, { headers: { 'If-Match': mergeEtag } });
      const merged = response.data;
      if (merged === null) throw new ApiError('invalid_response', 200);
      setResult(merged);
      onMerged(merged);
      await refreshAfterMerge();
    } catch (failure) {
      const code = failure instanceof ApiError ? failure.code : NETWORK_ERROR;
      if (code === 'edit_conflict') {
        // Something changed since the preview: read it again, and have the editor confirm what it now says.
        setRefusal({ kind: 'changed' });
        setTyped('');
        void preview.refetch();
      } else {
        setRefusal({ kind: 'code', code });
        // Only a self-match leaves the records as the preview showed them. Any other refusal (the records
        // gone, or an answer lost or unreadable) may mean the merge already happened: read the lists
        // again, and have a retry type the phrase again (A-R1-3).
        if (code !== 'merge_self_match') {
          setTyped('');
          void refreshAfterMerge();
        }
      }
    } finally {
      setCommitting(false);
    }
  }

  return (
    <aside
      ref={panelRef}
      tabIndex={-1}
      aria-label={copy.label}
      className="flex w-full max-w-list-pane-width flex-none flex-col self-start overflow-hidden rounded-2xl bg-surface-1 shadow-raised outline-none ring-1 ring-inset ring-divider"
    >
      <div className="flex items-center gap-2 border-b border-divider px-4 py-3">
        <Icon name="merge" size="lg" className="text-accent-text" />
        <h2 id={headingId} className="heading-2 flex-1 text-text-primary">
          {copy.title(entity, candidates.length)}
        </h2>
        <button
          type="button"
          aria-label={copy.close}
          onClick={onClose}
          className={`inline-flex size-8 items-center justify-center rounded-sm text-text-secondary hover:bg-surface-3 ${focusRing}`}
        >
          <Icon name="close" size="md" />
        </button>
      </div>

      {result !== null ? (
        <div role="status" className="flex flex-col gap-3 p-4">
          <span className="text-label flex items-center gap-2 font-semibold text-free">
            <Icon name="check" size="md" />
            {copy.doneTitle}
          </span>
          <p className="text-caption text-text-secondary">{copy.doneBody[entity]}</p>
          <MergeCountList entity={entity} counts={result.counts} />
        </div>
      ) : (
        <div className="flex flex-col gap-3 p-4">
          <StepLabel id={survivorStepId}>{copy.survivorStep[entity]}</StepLabel>
          <div role="radiogroup" aria-labelledby={survivorStepId} className="flex flex-col gap-2">
            {candidates.map((candidate) => (
              <SurvivorCard
                key={candidate.id}
                kind={entity}
                candidate={candidate}
                group={group}
                checked={candidate.id === survivorId}
                onChoose={() => chooseSurvivor(candidate.id)}
              />
            ))}
          </div>

          <StepLabel>{copy.previewStep}</StepLabel>
          {preview.isPending ? (
            <p role="status" className="text-caption text-text-tertiary">
              {copy.loading}
            </p>
          ) : preview.isError ? (
            <div className="flex flex-col items-start gap-2 rounded-md bg-error-container p-3">
              <p className="text-caption text-error">{refusalCopy(entity, preview.error.code)}</p>
              <Button variant="secondary" size="xs" onClick={() => void preview.refetch()}>
                {toastCopy.retry}
              </Button>
            </div>
          ) : body !== null ? (
            <MergeSummary entity={entity} preview={body} />
          ) : null}

          <StepLabel>{copy.confirmStep}</StepLabel>
          {/* The step names what to type, as the board has it, so the field carries its name for screen readers only. */}
          <input
            type="text"
            aria-label={copy.phraseLabel}
            autoComplete="off"
            value={typed}
            onChange={(event) => setTyped(event.target.value)}
            className="text-body h-12 rounded-md bg-bg px-3 text-text-primary ring-1 ring-inset ring-divider-strong focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-focus-ring"
          />

          {refusal !== null ? (
            <p role="alert" className="text-caption rounded-md bg-error-container p-3 text-error">
              {refusal.kind === 'changed' ? copy.changed : refusalCopy(entity, refusal.code)}
            </p>
          ) : null}
        </div>
      )}

      <div className="flex items-center gap-2 border-t border-divider px-4 py-2">
        {result !== null ? (
          <>
            <span className="flex-1" />
            <Button variant="primary" size="sm" onClick={onClose}>
              {copy.done}
            </Button>
          </>
        ) : (
          <>
            <Button variant="ghost" size="sm" onClick={onClose} disabled={committing}>
              {copy.cancel}
            </Button>
            <span className="flex-1" />
            <Button
              variant="primary"
              size="sm"
              disabled={!ready}
              loading={committing}
              loadingLabel={copy.merging}
              onClick={() => void commit()}
            >
              <Icon name="merge" size="md" />
              {copy.confirm(body?.counts.matches ?? 0)}
            </Button>
          </>
        )}
      </div>
    </aside>
  );
}
