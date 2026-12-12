import { useState, type FormEvent, type ReactElement } from 'react';

import { addHiddenChannelName, removeHiddenChannelName } from '../../api/generated/admin';
import { ApiError, NETWORK_ERROR } from '../../api/http';
import { Button } from '../../components/Button/Button';
import { Icon } from '../../components/Icon/Icon';
import { useToast } from '../../components/Toast/Toast';
import { focusRing } from '../../components/focus';
import { copyForErrorCode, lists, toast as toastCopy } from '../../i18n/ar';
import { ListEmpty, ListError, ListSection, ListSkeleton } from './ListSection';
import { useHiddenNames, useRefreshLists } from './queries';

// A11's hidden channel names (contract admin-screens "A11 Lists"): a channel by this name is never shown
// on a match. One name per entry, normalized by the server. The D2 routes are idempotent and take no
// `If-Match` (research R7), so adding twice or removing twice is harmless.

const copy = lists.hidden;

export function HiddenNamesSection(): ReactElement {
  const { data, isPending, isError, error, refetch } = useHiddenNames();
  const refresh = useRefreshLists();
  const toast = useToast();
  const [name, setName] = useState('');
  const [busy, setBusy] = useState(false);

  const names = data?.data ?? [];

  async function run(action: () => Promise<unknown>): Promise<boolean> {
    setBusy(true);
    try {
      await action();
      return true;
    } catch (failure) {
      const code = failure instanceof ApiError ? failure.code : NETWORK_ERROR;
      toast.show({ kind: 'error', title: toastCopy.saveFailed, description: copyForErrorCode(code) });
      return false;
    } finally {
      setBusy(false);
      await refresh.hidden();
    }
  }

  async function hide(event: FormEvent<HTMLFormElement>): Promise<void> {
    event.preventDefault();
    const value = name.trim();
    if (value === '') return;
    if (await run(() => addHiddenChannelName({ name: value }))) setName('');
  }

  return (
    <ListSection title={copy.title} count={data ? names.length : null}>
      <p className="text-label flex items-center gap-2 rounded-lg bg-postponed-container p-3 font-semibold text-postponed">
        <Icon name="eyeOff" size="lg" />
        {copy.explanation}
      </p>

      <form noValidate onSubmit={(event) => void hide(event)} className="flex items-center gap-2">
        <input
          type="text"
          aria-label={copy.input}
          value={name}
          onChange={(event) => setName(event.target.value)}
          dir="auto"
          autoComplete="off"
          className="text-body h-12 min-w-0 flex-1 rounded-md bg-bg px-3 text-text-primary ring-1 ring-inset ring-divider-strong focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-focus-ring"
        />
        <Button type="submit" variant="primary" size="sm" disabled={busy}>
          {copy.hide}
        </Button>
      </form>

      {isPending ? (
        <ListSkeleton />
      ) : isError ? (
        <ListError code={error?.code ?? ''} onRetry={() => void refetch()} />
      ) : names.length === 0 ? (
        <ListEmpty title={copy.empty} body={copy.emptyBody} />
      ) : (
        <ul aria-label={copy.title} className="flex flex-wrap gap-2">
          {names.map((hidden) => (
            <li
              key={hidden.name}
              className="text-caption inline-flex h-8 items-center gap-1 rounded-md bg-surface-2 pe-1 ps-3 font-semibold text-text-primary"
            >
              {/* Most hidden names are Latin, but the server stores them normalized and some are Arabic: the isolate takes each one's own direction. */}
              <bdi>{hidden.name}</bdi>
              <button
                type="button"
                aria-label={copy.show(hidden.name)}
                disabled={busy}
                onClick={() => void run(() => removeHiddenChannelName(encodeURIComponent(hidden.name)))}
                className={`inline-flex size-6 items-center justify-center rounded-xs text-text-secondary hover:bg-surface-3 ${focusRing}`}
              >
                <Icon name="close" size="sm" />
              </button>
            </li>
          ))}
        </ul>
      )}
    </ListSection>
  );
}
