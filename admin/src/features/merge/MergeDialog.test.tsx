import { screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { HttpResponse, http as mswHttp } from 'msw';
import { describe, expect, it, vi } from 'vitest';

import { renderRtl } from '../../test/render';
import { server } from '../../test/server';
import { envelope, refusal } from '../../test/signedIn';
import { MergeDialog, type MergeCandidate } from './MergeDialog';

// The merge tool of A5 and A8 (contract admin-screens "Merge tool"; board "Teams"): choose the record
// that stays, read what moves, type «دمج», and only then does the commit go, under the preview's ETag.

const PREVIEW_ETAG = '"merge-101-933"';

const candidates: readonly MergeCandidate[] = [
  { id: 101, name: 'الأهلي', logo: null, context: 'الدوري القطري', detail: 'له شعار' },
  { id: 933, name: 'الاهلي', logo: null, context: 'الدوري القطري', detail: 'بلا شعار' },
];

const preview = (overrides: Record<string, unknown> = {}): Record<string, unknown> => ({
  survivor: { id: 101, name: 'الأهلي', logo: null },
  duplicates: [{ id: 933, name: 'الاهلي', logo: null }],
  matches: [
    { id: 48213, kickoff_at: '2026-10-30T13:15:00Z', home: 'الشحانية', away: 'الأهلي', side: 'away' },
    { id: 48001, kickoff_at: '2026-10-10T15:00:00Z', home: 'الأهلي', away: 'الغرافة', side: 'home' },
  ],
  counts: {
    matches: 2,
    follows: 37,
    aliases_added: 1,
    external_ids_moved: 1,
    external_ids_dropped: 1,
    links: 0,
    frequency_changes: 0,
  },
  dropped_external_ids: [{ source: 'ysscores', external_id: '3311' }],
  conflicts: [],
  ...overrides,
});

const result = { survivor_id: 101, merged_ids: [933], counts: preview()['counts'] };

interface Seen {
  previews: Record<string, unknown>[];
  commits: { body: Record<string, unknown>; ifMatch: string | null }[];
}

/** Answers the preview and the commit of `entity`; `commit` overrides the commit's answer. */
function serve(
  entity: 'teams' | 'channels',
  { previewBody = preview(), commit }: { previewBody?: Record<string, unknown>; commit?: () => Response } = {},
): Seen {
  const seen: Seen = { previews: [], commits: [] };
  server.use(
    mswHttp.post(`*/admin/api/${entity}/merge/preview`, async ({ request }) => {
      seen.previews.push((await request.json()) as Record<string, unknown>);
      return HttpResponse.json(envelope(previewBody), { headers: { ETag: PREVIEW_ETAG } });
    }),
    mswHttp.post(`*/admin/api/${entity}/merge`, async ({ request }) => {
      seen.commits.push({
        body: (await request.json()) as Record<string, unknown>,
        ifMatch: request.headers.get('If-Match'),
      });
      return commit ? commit() : HttpResponse.json(envelope(result));
    }),
  );
  return seen;
}

function renderDialog(entity: 'teams' | 'channels' = 'teams', items: readonly MergeCandidate[] = candidates) {
  const onClose = vi.fn();
  const onMerged = vi.fn();
  const view = renderRtl(<MergeDialog entity={entity} candidates={items} onClose={onClose} onMerged={onMerged} />);
  return { ...view, onClose, onMerged };
}

async function typePhrase(): Promise<void> {
  await userEvent.type(screen.getByRole('textbox', { name: 'تأكيد الدمج' }), 'دمج');
}

describe('MergeDialog (A5, A8)', () => {
  it('defaults the survivor to the first selected row and previews what moves', async () => {
    const seen = serve('teams');
    renderDialog();

    const panel = screen.getByRole('complementary', { name: 'أداة الدمج' });
    expect(within(panel).getByRole('heading', { name: 'دمج فريقين' })).toBeInTheDocument();
    expect(within(panel).getByRole('radio', { name: /الأهلي · الدوري القطري/ })).toBeChecked();
    expect(within(panel).getByRole('radio', { name: /الاهلي · الدوري القطري/ })).not.toBeChecked();

    await waitFor(() => expect(seen.previews).toEqual([{ survivor_id: 101, duplicate_ids: [933] }]));
    expect(await within(panel).findByTestId('merge-count-matches')).toHaveTextContent('2');
    expect(within(panel).getByTestId('merge-count-follows')).toHaveTextContent('37');
    expect(within(panel).getByTestId('merge-match-48213')).toHaveTextContent('الشحانية × الأهلي');
    expect(within(panel).getByTestId('merge-match-48001')).toHaveTextContent('الأهلي × الغرافة');
    expect(within(panel).getByTestId('merge-aliases')).toHaveTextContent('الاهلي');
    expect(within(panel).getByTestId('merge-dropped-ids')).toHaveTextContent('ysscores 3311');
    // Nothing is committed by reading the preview.
    expect(seen.commits).toHaveLength(0);
  });

  it('asks again when the editor picks the other survivor', async () => {
    const seen = serve('teams');
    renderDialog();

    await waitFor(() => expect(seen.previews).toHaveLength(1));
    await userEvent.click(screen.getByRole('radio', { name: /الاهلي · الدوري القطري/ }));

    await waitFor(() => expect(seen.previews.at(-1)).toEqual({ survivor_id: 933, duplicate_ids: [101] }));
  });

  it('keeps the merge disabled until «دمج» is typed, then commits under the preview ETag', async () => {
    const seen = serve('teams');
    const { onMerged, queryClient } = renderDialog();
    const invalidate = vi.spyOn(queryClient, 'invalidateQueries');

    const confirm = await screen.findByRole('button', { name: 'دمج ونقل مباراتين' });
    expect(confirm).toBeDisabled();

    await typePhrase();
    expect(confirm).toBeEnabled();
    await userEvent.click(confirm);

    await waitFor(() => expect(seen.commits).toHaveLength(1));
    expect(seen.commits[0]).toEqual({ body: { survivor_id: 101, duplicate_ids: [933] }, ifMatch: PREVIEW_ETAG });

    const done = await screen.findByRole('status');
    expect(done).toHaveTextContent('تم الدمج');
    expect(within(done).getByTestId('merge-count-follows')).toHaveTextContent('37');
    expect(onMerged).toHaveBeenCalledWith(result);
    // The table, the details and every match that named the duplicate are read again.
    expect(invalidate).toHaveBeenCalledWith({ queryKey: ['/admin/api/teams'] });
    expect(invalidate).toHaveBeenCalledWith({ queryKey: ['/admin/api/matches'] });
  });

  it('blocks the merge while the preview lists a conflict, naming its matches', async () => {
    const seen = serve('teams', {
      previewBody: preview({ conflicts: [{ code: 'merge_self_match', match_id: 48213 }] }),
    });
    renderDialog();

    const conflict = await screen.findByTestId('merge-conflicts');
    expect(conflict).toHaveTextContent('الشحانية × الأهلي');
    await typePhrase();

    expect(screen.getByRole('button', { name: 'دمج ونقل مباراتين' })).toBeDisabled();
    expect(seen.commits).toHaveLength(0);
  });

  it('names a conflict on a match outside the 200 listed by its id', async () => {
    serve('teams', { previewBody: preview({ conflicts: [{ code: 'merge_self_match', match_id: 50110 }] }) });
    renderDialog();

    expect(await screen.findByTestId('merge-conflicts')).toHaveTextContent('50110');
  });

  it('says the data changed and reloads the preview on 409 edit_conflict', async () => {
    const seen = serve('teams', {
      commit: () => HttpResponse.json(refusal('edit_conflict', { stale_ids: [933] }), { status: 409 }),
    });
    renderDialog();

    await typePhrase();
    await userEvent.click(await screen.findByRole('button', { name: 'دمج ونقل مباراتين' }));

    expect(await screen.findByRole('alert')).toHaveTextContent('تغيّرت البيانات منذ المعاينة');
    await waitFor(() => expect(seen.previews).toHaveLength(2));
    // The editor reads the new preview and types the phrase again.
    expect(screen.getByRole('textbox', { name: 'تأكيد الدمج' })).toHaveValue('');
    expect(screen.queryByText('تم الدمج')).not.toBeInTheDocument();
  });

  it('shows merge_self_match in Arabic and stays on the preview', async () => {
    serve('teams', {
      commit: () => HttpResponse.json(refusal('merge_self_match', { match_ids: [48213] }), { status: 409 }),
    });
    renderDialog();

    await typePhrase();
    await userEvent.click(await screen.findByRole('button', { name: 'دمج ونقل مباراتين' }));

    expect(await screen.findByRole('alert')).toHaveTextContent('مباراة تجمع');
    expect(screen.getByRole('button', { name: 'دمج ونقل مباراتين' })).toBeInTheDocument();
  });

  it('merges channels through their own routes and shows merge_not_duplicates in Arabic', async () => {
    const seen = serve('channels', {
      previewBody: preview({ matches: [], counts: { ...(preview()['counts'] as object), matches: 0, links: 4 } }),
      commit: () => HttpResponse.json(refusal('merge_not_duplicates'), { status: 409 }),
    });
    renderDialog('channels', [
      { id: 501, name: 'beIN SPORTS 1', logo: null, context: null, detail: '11013 H 27500' },
      { id: 502, name: 'beIN SPORTS 1 HD', logo: null, context: null, detail: '11013 H 27500' },
    ]);

    expect(screen.getByRole('heading', { name: 'دمج قناتين' })).toBeInTheDocument();
    await waitFor(() => expect(seen.previews).toEqual([{ survivor_id: 501, duplicate_ids: [502] }]));
    expect(await screen.findByTestId('merge-count-links')).toHaveTextContent('4');

    await typePhrase();
    await userEvent.click(screen.getByRole('button', { name: 'دمج' }));

    expect(await screen.findByRole('alert')).toHaveTextContent('أقمار مختلفة');
  });

  // B1's draft refuses some merges at the preview already (contract admin-api "Merges").
  it('shows a refused preview in Arabic, with nothing to commit', async () => {
    const seen = serve('channels');
    server.use(
      mswHttp.post('*/admin/api/channels/merge/preview', () =>
        HttpResponse.json(refusal('merge_not_duplicates'), { status: 409 }),
      ),
    );
    renderDialog('channels', [
      { id: 501, name: 'beIN SPORTS 1', logo: null, context: null, detail: '11013 H 27500' },
      { id: 503, name: 'beIN SPORTS 1 Eutelsat', logo: null, context: null, detail: '11013 H 27500' },
    ]);

    expect(await screen.findByText(/أقمار مختلفة/)).toBeInTheDocument();
    await typePhrase();
    expect(screen.getByRole('button', { name: 'دمج' })).toBeDisabled();
    expect(seen.commits).toHaveLength(0);
  });

  // B1's contract also refuses teams of different sports with `merge_not_duplicates`: the copy names
  // the teams' reason, not the channels' satellites.
  it('says why two teams are not duplicates', async () => {
    serve('teams');
    server.use(
      mswHttp.post('*/admin/api/teams/merge/preview', () => HttpResponse.json(refusal('merge_not_duplicates'), { status: 409 })),
    );
    renderDialog();

    expect(await screen.findByText(/الفرق من رياضات مختلفة/)).toBeInTheDocument();
    expect(screen.queryByText(/أقمار مختلفة/)).not.toBeInTheDocument();
  });

  it('says a record is gone when the commit answers merge_entity_not_found', async () => {
    serve('teams', {
      commit: () => HttpResponse.json(refusal('merge_entity_not_found', { ids: [933] }), { status: 404 }),
    });
    renderDialog();

    await typePhrase();
    await userEvent.click(await screen.findByRole('button', { name: 'دمج ونقل مباراتين' }));

    expect(await screen.findByRole('alert')).toHaveTextContent('غير موجود أو دُمج من قبل');
    expect(screen.queryByText('تم الدمج')).not.toBeInTheDocument();
  });

  // A-R1-3: a commit that finds the records gone, or whose answer was lost, may have merged. The lists
  // are read again, and a retry needs the phrase typed again.
  it.each([
    ['merge_entity_not_found', () => HttpResponse.json(refusal('merge_entity_not_found', { ids: [933] }), { status: 404 })],
    ['a lost answer', () => HttpResponse.error()],
  ])('reads the lists again after a commit refused with %s', async (_label, answer) => {
    serve('teams', { commit: answer });
    const { queryClient } = renderDialog();
    const invalidate = vi.spyOn(queryClient, 'invalidateQueries');

    await typePhrase();
    await userEvent.click(await screen.findByRole('button', { name: 'دمج ونقل مباراتين' }));

    await screen.findByRole('alert');
    await waitFor(() => expect(invalidate).toHaveBeenCalledWith({ queryKey: ['/admin/api/teams'] }));
    expect(invalidate).toHaveBeenCalledWith({ queryKey: ['/admin/api/matches'] });
    expect(screen.getByRole('textbox', { name: 'تأكيد الدمج' })).toHaveValue('');
    expect(screen.getByRole('button', { name: 'دمج ونقل مباراتين' })).toBeDisabled();
  });

  // A record without a logo looks as it does in its own table: a team's initial (A5), a channel's TV
  // mark (A8), never the first letter of a Latin channel name.
  it('draws a missing logo as each table does', async () => {
    serve('channels');
    renderDialog('channels', [
      { id: 501, name: 'beIN SPORTS 1', logo: null, context: null, detail: '11013 H 27500' },
      { id: 502, name: 'beIN SPORTS 1 HD', logo: null, context: null, detail: '11013 H 27500' },
    ]);

    const panel = screen.getByRole('complementary', { name: 'أداة الدمج' });
    expect(within(panel).getAllByTestId('merge-logo-placeholder-channels')).toHaveLength(2);
    expect(within(panel).queryByTestId('merge-logo-placeholder-teams')).not.toBeInTheDocument();
  });

  it('closes on «إلغاء» without committing', async () => {
    const seen = serve('teams');
    const { onClose } = renderDialog();

    await screen.findByTestId('merge-count-matches');
    await userEvent.click(screen.getByRole('button', { name: 'إلغاء' }));

    expect(onClose).toHaveBeenCalled();
    expect(seen.commits).toHaveLength(0);
  });
});

describe('the merge copy', () => {
  it('counts what is merged and moved in Arabic, with Western digits', async () => {
    const { merge: mergeCopy } = await import('../../i18n/ar');
    expect(mergeCopy.title('teams', 2)).toBe('دمج فريقين');
    expect(mergeCopy.title('teams', 3)).toBe('دمج 3 فرق');
    expect(mergeCopy.title('teams', 11)).toBe('دمج 11 فريقاً');
    expect(mergeCopy.title('channels', 2)).toBe('دمج قناتين');
    expect(mergeCopy.title('channels', 5)).toBe('دمج 5 قنوات');
    expect(mergeCopy.title('channels', 11)).toBe('دمج 11 قناة');
    expect(mergeCopy.confirm(0)).toBe('دمج');
    expect(mergeCopy.confirm(1)).toBe('دمج ونقل مباراة');
    expect(mergeCopy.confirm(2)).toBe('دمج ونقل مباراتين');
    expect(mergeCopy.confirm(7)).toBe('دمج ونقل 7 مباريات');
    expect(mergeCopy.confirm(14)).toBe('دمج ونقل 14 مباراة');
  });
});
