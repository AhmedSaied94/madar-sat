import { screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { HttpResponse, http as mswHttp } from 'msw';
import type { ReactElement, ReactNode } from 'react';
import { describe, expect, it } from 'vitest';

import { ToastProvider } from '../../components/Toast/Toast';
import { SessionProvider } from '../auth/session';
import { cairoDay, cairoDayBounds, shiftCairoDay } from '../../lib/cairoTime';
import { renderRtl } from '../../test/render';
import { server } from '../../test/server';
import { MatchesPage } from './MatchesPage';

const envelope = (data: unknown, meta: Record<string, unknown> = {}): Record<string, unknown> => ({
  success: true,
  data,
  error: null,
  meta,
});

const team = (name: string) => ({ id: 1, name, logo: null });

const rows = [
  {
    id: 48213,
    match_date: '2026-10-31',
    kickoff_at: '2026-10-31T18:00:00Z',
    time_tbd: false,
    status: 'scheduled',
    estimated: false,
    score: null,
    competition: { id: 12, name: 'الدوري المصري الممتاز', logo: null, priority: 3, stage: 'الجولة 9' },
    home: team('الأهلي'),
    away: team('الزمالك'),
    channel_count: 14,
    broadcaster_count: 0,
    missing_channels: false,
    commentator: { id: 7, name: 'مدحت شلبي' },
    sources: ['ysscores', 'livesoccertv'],
    locked: true,
    etag: '"row-48213"',
  },
  {
    id: 48214,
    match_date: '2026-10-31',
    kickoff_at: '2026-10-31T15:00:00Z',
    time_tbd: false,
    status: 'live',
    estimated: true,
    score: { home: 1, away: 0, home_pen: null, away_pen: null },
    competition: { id: 12, name: 'الدوري المصري الممتاز', logo: null, priority: 3, stage: 'الجولة 9' },
    home: team('البنك الأهلي'),
    away: team('المصري'),
    channel_count: 0,
    broadcaster_count: 0,
    missing_channels: true,
    commentator: null,
    sources: ['yallakora', 'legacy'],
    locked: false,
    etag: '"row-48214"',
  },
  {
    id: 48215,
    match_date: '2026-10-31',
    kickoff_at: null,
    time_tbd: true,
    status: 'postponed',
    estimated: false,
    score: null,
    competition: { id: 40, name: 'دوري أبطال آسيا 2', logo: null, priority: 5, stage: 'الجولة 3' },
    home: team('النهضة'),
    away: team('الريان'),
    channel_count: 29,
    broadcaster_count: 1,
    missing_channels: false,
    commentator: { id: 9, name: 'حسن العيدروس' },
    sources: ['manual'],
    locked: false,
    etag: '"row-48215"',
  },
];

const session = (role: 'admin' | 'editor') => ({
  access_token: 't',
  token_type: 'Bearer',
  expires_in: 900,
  admin: { id: 1, email: `${role}@example.com`, name: 'سارة', role },
});

const listRequests: URL[] = [];

function serveMatches(role: 'admin' | 'editor' = 'editor', list: readonly unknown[] = rows): void {
  listRequests.length = 0;
  server.use(
    mswHttp.post('*/admin/api/auth/refresh', () => HttpResponse.json(envelope(session(role)))),
    mswHttp.get('*/admin/api/matches', ({ request }) => {
      listRequests.push(new URL(request.url));
      return HttpResponse.json(envelope(list, { count: list.length }));
    }),
    mswHttp.get('*/admin/api/competitions', () =>
      HttpResponse.json(
        envelope([
          { id: 12, sport: 'football', name: 'الدوري المصري الممتاز', logo: null, logo_asset_id: null, priority: 3, etag: '"c-12"' },
          { id: 40, sport: 'football', name: 'دوري أبطال آسيا 2', logo: null, logo_asset_id: null, priority: 5, etag: '"c-40"' },
        ]),
      ),
    ),
    mswHttp.get('*/admin/api/sources', () =>
      HttpResponse.json(
        envelope([
          {
            name: 'ysscores',
            kind: 'scraper',
            is_enabled: true,
            breaker: 'closed',
            breaker_opened_at: null,
            consecutive_failures: 0,
            paused: false,
            last_success_at: null,
            last_run: null,
            items_24h: [],
            error_rate_24h: null,
            running: false,
            live: null,
            retired_at: null,
          },
          {
            name: 'legacy',
            kind: 'scraper',
            is_enabled: true,
            breaker: 'closed',
            breaker_opened_at: null,
            consecutive_failures: 0,
            paused: false,
            last_success_at: null,
            last_run: null,
            items_24h: [],
            error_rate_24h: null,
            running: false,
            live: null,
            retired_at: null,
          },
        ]),
      ),
    ),
  );
}

function Providers({ children }: { children: ReactNode }): ReactElement {
  return (
    <SessionProvider>
      <ToastProvider>{children}</ToastProvider>
    </SessionProvider>
  );
}

function renderPage(role: 'admin' | 'editor' = 'editor', list: readonly unknown[] = rows) {
  serveMatches(role, list);
  return renderRtl(<MatchesPage />, { wrapper: Providers });
}

/** The list has answered once a row is on screen. */
const waitForRows = () => screen.findByTestId('match-row-48213');

describe('MatchesPage (A3)', () => {
  it('asks for one Cairo day and shows it in the tabs', async () => {
    renderPage();

    await waitForRows();

    const today = cairoDay(new Date().toISOString());
    const bounds = cairoDayBounds(today);
    const url = listRequests.at(-1);
    expect(url?.searchParams.get('from')).toBe(bounds.from);
    expect(url?.searchParams.get('to')).toBe(bounds.to);

    // The tabs step the same Cairo day boundaries, not the browser's zone.
    await userEvent.click(screen.getByRole('button', { name: 'غداً' }));
    await waitFor(() => expect(listRequests.at(-1)?.searchParams.get('from')).toBe(cairoDayBounds(shiftCairoDay(today, 1)).from));
  });

  it('sends the four filters as query parameters', async () => {
    renderPage();
    await waitForRows();

    await userEvent.selectOptions(screen.getByLabelText('البطولة'), '40');
    await userEvent.selectOptions(screen.getByLabelText('المصدر'), 'ysscores');
    await userEvent.selectOptions(screen.getByLabelText('الحالة'), 'live');
    await userEvent.click(screen.getByRole('button', { name: 'بلا قنوات فقط' }));

    await waitFor(() => {
      const url = listRequests.at(-1);
      expect(url?.searchParams.get('competition_id')).toBe('40');
      expect(url?.searchParams.get('source')).toBe('ysscores');
      expect(url?.searchParams.get('status')).toBe('live');
      expect(url?.searchParams.get('missing_channels')).toBe('true');
    });
  });

  it('groups rows by competition with time, teams, status, channels, commentator, sources and the lock', async () => {
    renderPage();

    await waitForRows();
    const group = screen.getByRole('columnheader', { name: /الدوري المصري الممتاز · الجولة 9/ });
    expect(group).toHaveTextContent('2');

    const first = screen.getByTestId('match-row-48213');
    expect(first).toHaveTextContent('8:00');
    expect(first).toHaveTextContent('الأهلي');
    expect(first).toHaveTextContent('الزمالك');
    expect(first).toHaveTextContent('مجدولة');
    expect(first).toHaveTextContent('14');
    expect(first).toHaveTextContent('مدحت شلبي');
    expect(first).toHaveTextContent('YSS');
    expect(first).toHaveTextContent('LST');
    // The shared table names the lock glyph itself (A-F2).
    expect(first.querySelector('[aria-label="قيمة مقفلة: لن يغيّرها الاستيراد"]')).not.toBeNull();

    const live = screen.getByTestId('match-row-48214');
    expect(live).toHaveTextContent('مباشر · تقديري');
    expect(live).toHaveTextContent('0');
    // The real source names, not the old placeholders: yallakora is YK, and an unknown origin keeps
    // its own name instead of borrowing another source's code (A-R1-13).
    expect(live).toHaveTextContent('YK');
    expect(live).toHaveTextContent('legacy');

    // A match with no kickoff yet says so rather than showing a dash (A-R1-24).
    expect(screen.getByTestId('match-row-48215')).toHaveTextContent('لم يُحدد');
  });

  it('shows the skeleton while loading and the empty state when the day has no matches', async () => {
    renderPage('editor', []);

    expect(screen.getByTestId('matches-skeleton')).toBeInTheDocument();
    expect(await screen.findByText('لا مباريات في هذا اليوم')).toBeInTheDocument();
  });

  it('offers the all-clear state when the missing-channels filter finds nothing', async () => {
    renderPage('editor', []);
    await screen.findByText('لا مباريات في هذا اليوم');

    await userEvent.click(screen.getByRole('button', { name: 'بلا قنوات فقط' }));

    expect(await screen.findByText('كل مباريات اليوم لها قنوات')).toBeInTheDocument();
  });

  it('changes the competition of the selection for an editor, with each row version', async () => {
    let sent: Record<string, unknown> | null = null;
    let detailReads = 0;
    renderPage('editor');
    await waitForRows();

    server.use(
      // A bulk action must not read every match first: the list already carried the version (A-R1-3).
      mswHttp.get('*/admin/api/matches/:id', () => {
        detailReads += 1;
        return HttpResponse.json(envelope({}), { headers: { ETag: '"fresh"' } });
      }),
      mswHttp.post('*/admin/api/matches/bulk', async ({ request }) => {
        sent = (await request.json()) as Record<string, unknown>;
        return HttpResponse.json(envelope({ updated: [{ id: 48213, etag: '"new"' }] }));
      }),
    );

    await userEvent.click(within(screen.getByTestId('match-row-48213')).getByRole('checkbox'));
    await userEvent.click(screen.getByRole('button', { name: 'تغيير البطولة' }));
    const dialog = screen.getByRole('alertdialog', { name: 'تغيير بطولة المباريات المحددة' });
    await userEvent.selectOptions(within(dialog).getByLabelText('البطولة'), '40');
    await userEvent.click(screen.getByRole('button', { name: 'تغيير' }));

    await waitFor(() => expect(sent).not.toBeNull());
    expect(sent).toMatchObject({
      action: 'change_competition',
      competition_id: 40,
      items: [{ id: 48213, etag: '"row-48213"' }],
    });
    expect(detailReads).toBe(0);
  });

  it('names the stale rows by their teams when a bulk write answers 409', async () => {
    renderPage('editor');
    await waitForRows();
    const listsBefore = listRequests.length;

    server.use(
      mswHttp.post('*/admin/api/matches/bulk', () =>
        HttpResponse.json(
          {
            success: false,
            data: null,
            error: { code: 'edit_conflict', message: 'x' },
            meta: { stale_ids: [48213] },
          },
          { status: 409 },
        ),
      ),
    );

    await userEvent.click(within(screen.getByTestId('match-row-48213')).getByRole('checkbox'));
    await userEvent.click(screen.getByRole('button', { name: 'تغيير البطولة' }));
    const dialog = screen.getByRole('alertdialog', { name: 'تغيير بطولة المباريات المحددة' });
    await userEvent.selectOptions(within(dialog).getByLabelText('البطولة'), '40');
    await userEvent.click(screen.getByRole('button', { name: 'تغيير' }));

    // The rows are named by their teams, each in its own direction island; the numeric ids are gone (A-R2-9).
    const alert = await within(screen.getByRole('toolbar')).findByText(/تغيّرت هذه المباريات منذ عرض القائمة/);
    expect(alert).toHaveTextContent('الأهلي × الزمالك');
    expect(alert).not.toHaveTextContent('48213');
    // And the list refetches, so a retry is made against the versions that exist (A-R2-9).
    await waitFor(() => expect(listRequests.length).toBeGreaterThan(listsBefore));
  });

  it('keeps channel removal for an admin, behind the typed phrase, and sends it', async () => {
    let sent: Record<string, unknown> | null = null;
    renderPage('admin');
    await waitForRows();

    server.use(
      mswHttp.post('*/admin/api/matches/bulk', async ({ request }) => {
        sent = (await request.json()) as Record<string, unknown>;
        return HttpResponse.json(envelope({ updated: [{ id: 48213, etag: '"new"' }] }));
      }),
    );

    await userEvent.click(within(screen.getByTestId('match-row-48213')).getByRole('checkbox'));
    await userEvent.click(screen.getByRole('button', { name: 'إزالة القنوات' }));

    const dialog = screen.getByRole('alertdialog', { name: 'إزالة القنوات من 1 مباراة؟' });
    const confirm = within(dialog).getByRole('button', { name: 'إزالة القنوات' });
    expect(confirm).toBeDisabled();

    await userEvent.type(within(dialog).getByLabelText(/للتأكيد اكتب/), 'إزالة القنوات من 1');
    expect(confirm).toBeEnabled();
    await userEvent.click(confirm);

    await waitFor(() => expect(sent).not.toBeNull());
    expect(sent).toMatchObject({
      action: 'remove_channels',
      channel_ids: null,
      items: [{ id: 48213, etag: '"row-48213"' }],
    });
  });

  it('hides channel removal from an editor', async () => {
    renderPage('editor');
    await waitForRows();

    await userEvent.click(within(screen.getByTestId('match-row-48213')).getByRole('checkbox'));

    expect(screen.queryByRole('button', { name: 'إزالة القنوات' })).not.toBeInTheDocument();
  });

  it('has «إضافة مباراة» and no delete action anywhere', async () => {
    renderPage();
    await waitForRows();

    expect(screen.getByRole('link', { name: 'إضافة مباراة' })).toHaveAttribute('href', '/matches/new');
    expect(screen.queryByRole('button', { name: /حذف/ })).not.toBeInTheDocument();
  });
});
