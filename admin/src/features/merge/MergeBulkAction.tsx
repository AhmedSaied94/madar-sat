import { useId, type ReactElement } from 'react';

import { Button } from '../../components/Button/Button';
import { Icon } from '../../components/Icon/Icon';
import { merge as copy } from '../../i18n/ar';

// «دمج» in a table's bulk bar (contract admin-screens "Merge tool"): shown from two selected rows, and
// switched off, with the reason beside it, when the server would refuse the merge anyway.

/** A survivor and at most ten duplicates (contract admin-api: 1–10 `duplicate_ids`). */
export const MAX_MERGE_ROWS = 11;

/** Why `count` selected rows can't be merged, or null when they can. `extra` is the screen's own rule. */
export function mergeBlocker(count: number, extra: string | null = null): string | null {
  if (count > MAX_MERGE_ROWS) return copy.tooMany;
  return extra;
}

interface MergeBulkActionProps {
  count: number;
  /** The reason the merge is off; null when it is on. */
  blocker: string | null;
  onMerge: () => void;
}

export function MergeBulkAction({ count, blocker, onMerge }: MergeBulkActionProps): ReactElement | null {
  const reasonId = useId();
  if (count < 2) return null;
  return (
    <span className="flex items-center gap-2">
      {blocker !== null ? (
        <span id={reasonId} className="text-caption text-text-on-inverse">
          {blocker}
        </span>
      ) : null}
      <Button
        size="sm"
        variant="secondary"
        disabled={blocker !== null}
        aria-describedby={blocker !== null ? reasonId : undefined}
        onClick={onMerge}
      >
        <Icon name="merge" size="md" />
        {copy.action}
      </Button>
    </span>
  );
}
