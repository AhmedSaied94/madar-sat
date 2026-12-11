import { useId, type ReactElement, type ReactNode } from 'react';

import { EmptyState } from '../../components/EmptyState/EmptyState';
import { copyForErrorCode, lists as copy } from '../../i18n/ar';

// One A11 box (board "Lists"): a titled section with its count and action, and the three states each
// list has on its own: loading, failed with a retry, and empty.

const SKELETON_ROWS = 4;

interface ListSectionProps {
  title: string;
  count: number | null;
  action?: ReactNode;
  children: ReactNode;
}

export function ListSection({ title, count, action, children }: ListSectionProps): ReactElement {
  const headingId = useId();
  return (
    <section aria-labelledby={headingId} className="flex min-w-0 flex-col rounded-2xl bg-surface-1 ring-1 ring-inset ring-divider">
      <div className="flex items-center gap-2 border-b border-divider px-4 py-3">
        <h2 id={headingId} className="heading-2 text-text-primary">
          {title}
        </h2>
        {count !== null ? (
          <span
            data-testid="list-count"
            className="text-micro inline-flex h-5 items-center rounded-pill bg-surface-3 px-2 tabular-nums text-text-secondary"
          >
            {count}
          </span>
        ) : null}
        <span className="flex-1" />
        {action}
      </div>
      <div className="flex flex-col gap-3 p-4">{children}</div>
    </section>
  );
}

export function ListSkeleton(): ReactElement {
  return (
    <div role="status" className="flex flex-col gap-2">
      <span className="sr-only">{copy.loading}</span>
      {Array.from({ length: SKELETON_ROWS }, (_, index) => (
        <div key={index} data-testid="list-skeleton" aria-hidden="true" className="h-12 rounded-lg bg-surface-2 motion-safe:animate-pulse" />
      ))}
    </div>
  );
}

export function ListError({ code, onRetry }: { code: string; onRetry: () => void }): ReactElement {
  return <EmptyState kind="error" title={copyForErrorCode(code)} body={copy.loadFailed} action={{ label: copy.retry, onClick: onRetry }} />;
}

export function ListEmpty({ title, body }: { title: string; body: string }): ReactElement {
  return <EmptyState kind="empty" title={title} body={body} />;
}
