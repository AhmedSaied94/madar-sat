import type { ReactElement } from 'react';

import type { MergeCounts, MergeMatch, MergePreview } from '../../api/generated/admin.schemas';
import { Icon } from '../../components/Icon/Icon';
import { copyForErrorCode, merge as copy } from '../../i18n/ar';
import { cairoDay, formatCairoClock, formatCairoDayLabel } from '../../lib/cairoTime';
import type { MergeKind } from './queries';
import { WindowedList } from './WindowedList';

// What a merge moves (board "Teams", step 2), and what it moved once it is done: the counts, the
// matches whose side changes, the names that become aliases, the external IDs dropped, and the
// conflicts that block it. Pure: it draws the preview it is given.

/** The counts each entity's merge reports; a team merge moves no match links or frequency history. */
const COUNT_KEYS: Record<MergeKind, readonly (keyof MergeCounts)[]> = {
  teams: ['matches', 'follows', 'aliases_added', 'external_ids_moved', 'external_ids_dropped'],
  channels: ['links', 'frequency_changes', 'follows', 'aliases_added'],
};

export function MergeCountList({ entity, counts }: { entity: MergeKind; counts: MergeCounts }): ReactElement {
  return (
    <dl className="grid grid-cols-2 gap-2">
      {COUNT_KEYS[entity].map((key) => (
        // An odd last count takes the whole row, so the grid never ends on a lone half.
        <div key={key} className="flex flex-col gap-1 rounded-md bg-surface-2 px-3 py-2 last:odd:col-span-2">
          <dt className="text-micro text-text-secondary">{copy.counts[key]}</dt>
          <dd data-testid={`merge-count-${key}`} className="text-label font-semibold tabular-nums text-text-primary">
            {counts[key]}
          </dd>
        </div>
      ))}
    </dl>
  );
}

function kickoffLabel(kickoff: string | null): string {
  if (kickoff === null) return copy.unknownKickoff;
  const clock = formatCairoClock(kickoff);
  return `${formatCairoDayLabel(cairoDay(kickoff))} · ${clock.time} ${clock.period}`;
}

function MatchLine({ match }: { match: MergeMatch }): ReactElement {
  return (
    <div data-testid={`merge-match-${match.id}`} className="flex h-12 items-center gap-2 border-b border-divider px-3">
      <Icon name="ball" size="md" className="flex-none text-text-tertiary" />
      <span className="text-caption min-w-0 flex-1 truncate text-text-primary">
        <bdi>{match.home}</bdi> × <bdi>{match.away}</bdi>
      </span>
      {match.side ? (
        <span className="text-micro flex-none rounded-xs bg-surface-3 px-2 py-1 text-text-secondary">{copy.side[match.side]}</span>
      ) : null}
      <span className="text-micro flex-none tabular-nums text-text-tertiary">{kickoffLabel(match.kickoff_at)}</span>
    </div>
  );
}

function Conflicts({ preview }: { preview: MergePreview }): ReactElement {
  const byId = new Map(preview.matches.map((match) => [match.id, match]));
  return (
    <div data-testid="merge-conflicts" className="flex flex-col gap-2 rounded-md bg-error-container p-3 text-error">
      <span className="text-caption flex items-center gap-2 font-semibold">
        <Icon name="alert" size="md" />
        {copy.conflictsTitle}
      </span>
      <ul className="flex flex-col gap-1">
        {preview.conflicts.map((conflict) => {
          const match = byId.get(conflict.match_id);
          return (
            <li key={`${conflict.code}-${conflict.match_id}`} className="text-caption">
              {copy.conflict[conflict.code] ?? copyForErrorCode(conflict.code)}
              {': '}
              {match ? (
                <>
                  <bdi>{match.home}</bdi> × <bdi>{match.away}</bdi>
                </>
              ) : (
                copy.conflictMatch(conflict.match_id)
              )}
            </li>
          );
        })}
      </ul>
    </div>
  );
}

export function MergeSummary({ entity, preview }: { entity: MergeKind; preview: MergePreview }): ReactElement {
  const shown = preview.matches.length;
  const total = preview.counts.matches;

  return (
    <div className="flex flex-col gap-3">
      {preview.conflicts.length > 0 ? <Conflicts preview={preview} /> : null}

      <MergeCountList entity={entity} counts={preview.counts} />

      <div className="overflow-hidden rounded-lg bg-bg ring-1 ring-inset ring-divider">
        {shown === 0 ? (
          <p className="text-caption p-3 text-text-tertiary">{copy.noMatches}</p>
        ) : (
          <WindowedList
            label={copy.matchesTitle}
            items={preview.matches}
            itemKey={(match) => String(match.id)}
            renderItem={(match) => <MatchLine match={match} />}
          />
        )}
        {shown > 0 && total > shown ? (
          <p className="text-micro px-3 py-2 text-text-tertiary">{copy.matchesCapped(shown, total)}</p>
        ) : null}
      </div>

      {preview.duplicates.length > 0 ? (
        <div data-testid="merge-aliases" className="flex flex-wrap items-center gap-2">
          <Icon name="link" size="md" className="text-text-tertiary" />
          <span className="text-caption text-text-secondary">{copy.aliasesTitle}</span>
          {preview.duplicates.map((duplicate) => (
            <bdi key={duplicate.id} className="text-micro rounded-xs bg-surface-2 px-2 py-1 text-text-primary">
              {duplicate.name}
            </bdi>
          ))}
        </div>
      ) : null}

      {preview.dropped_external_ids.length > 0 ? (
        <div data-testid="merge-dropped-ids" className="flex flex-col gap-1">
          <span className="text-caption text-text-secondary">{copy.droppedTitle}</span>
          <span className="flex flex-wrap gap-1">
            {preview.dropped_external_ids.map((dropped) => (
              <bdi
                key={`${dropped.source}-${dropped.external_id}`}
                dir="ltr"
                className="text-micro rounded-xs bg-surface-2 px-2 py-1 font-mono text-text-secondary"
              >
                {`${dropped.source} ${dropped.external_id}`}
              </bdi>
            ))}
          </span>
        </div>
      ) : null}
    </div>
  );
}
