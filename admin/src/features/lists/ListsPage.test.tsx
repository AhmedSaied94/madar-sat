import { screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { HttpResponse, http as mswHttp } from 'msw';
import type { ReactElement, ReactNode } from 'react';
import { describe, expect, it } from 'vitest';

import { ToastProvider } from '../../components/Toast/Toast';
import { renderRtl } from '../../test/render';
import { server } from '../../test/server';
import { envelope, refusal } from '../../test/signedIn';
import { ListsPage } from './ListsPage';

// A11 Lists (contract admin-screens "A11 Lists"; board "Lists"): the broadcaster presets A4 offers as
// quick choices, with add, rename and delete under each item's `version`, and the hidden channel names
// with add and remove (T059).

const presets = [
  { id: 3, name: 'ON Sport 1', logo: 'https://media.example/on1.webp', logo_asset_id: 41, version: '"p-3-2"' },
  { id: 4, name: 'STARZPLAY', logo: null, logo_asset_id: null, version: '"p-4-1"' },
];

const hiddenNames = [{ name: 'beIN 4K' }, { name: 'IRIB Baran' }];

interface Seen {
  presetReads: number;
  hiddenReads: number;
  posts: Record<string, unknown>[];
  patches: { id: string; body: Record<string, unknown>; ifMatch: string | null }[];
  deletes: { id: string; ifMatch: string | null }[];
  hides: Record<string, unknown>[];
  shows: string[];
}

function serve({
  presetRows = presets,
  hiddenRows = hiddenNames,
}: { presetRows?: readonly Record<string, unknown>[]; hiddenRows?: readonly Record<string, unknown>[] } = {}): Seen {
  const seen: Seen = { presetReads: 0, hiddenReads: 0, posts: [], patches: [], deletes: [], hides: [], shows: [] };
  server.use(
    mswHttp.get('*/admin/api/broadcast-presets', () => {
      seen.presetReads += 1;
      return HttpResponse.json(envelope(presetRows));
    }),
    mswHttp.post('*/admin/api/broadcast-presets', async ({ request }) => {
      const body = (await request.json()) as Record<string, unknown>;
      seen.posts.push(body);
      return HttpResponse.json(envelope({ id: 9, logo: null, logo_asset_id: null, version: '"p-9-1"', ...body }), {
        status: 201,
      });
    }),
    mswHttp.patch('*/admin/api/broadcast-presets/:id', async ({ request, params }) => {
      const body = (await request.json()) as Record<string, unknown>;
      seen.patches.push({ id: String(params['id']), body, ifMatch: request.headers.get('If-Match') });
      return HttpResponse.json(envelope({ ...presets[0], ...body, version: '"p-3-3"' }));
    }),
    mswHttp.delete('*/admin/api/broadcast-presets/:id', ({ request, params }) => {
      seen.deletes.push({ id: String(params['id']), ifMatch: request.headers.get('If-Match') });
      // B1's draft answers `200` with the null envelope; contract admin-api says `204`.
      return HttpResponse.json(envelope(null));
    }),
    mswHttp.get('*/admin/api/hidden-channel-names', () => {
      seen.hiddenReads += 1;
      return HttpResponse.json(envelope(hiddenRows));
    }),
    mswHttp.post('*/admin/api/hidden-channel-names', async ({ request }) => {
      const body = (await request.json()) as Record<string, unknown>;
      seen.hides.push(body);
      return HttpResponse.json(envelope(body), { status: 201 });
    }),
    mswHttp.delete('*/admin/api/hidden-channel-names/:name', ({ params }) => {
      seen.shows.push(String(params['name']));
      return HttpResponse.json(envelope(null));
    }),
  );
  return seen;
}

function Providers({ children }: { children: ReactNode }): ReactElement {
  return <ToastProvider>{children}</ToastProvider>;
}

const renderPage = () => renderRtl(<ListsPage />, { wrapper: Providers });

const presetsSection = () => screen.getByRole('region', { name: /جهات البث الجاهزة/ });
const hiddenSection = () => screen.getByRole('region', { name: /أسماء القنوات المخفية/ });

describe('A11 Lists', () => {
  it('shows the presets and the hidden names, each with its count and the board’s explanations', async () => {
    serve();
    renderPage();

    expect(screen.getByRole('heading', { level: 1, name: 'القوائم' })).toBeInTheDocument();
    const presetsBox = within(presetsSection());
    expect(await presetsBox.findByText('ON Sport 1')).toBeInTheDocument();
    expect(presetsBox.getByText('STARZPLAY')).toBeInTheDocument();
    expect(presetsBox.getByTestId('list-count')).toHaveTextContent('2');

    const hiddenBox = within(hiddenSection());
    expect(await hiddenBox.findByText('beIN 4K')).toBeInTheDocument();
    expect(hiddenBox.getByText('القنوات في هذه القائمة لا تظهر على أي مباراة')).toBeInTheDocument();
    expect(hiddenBox.getByTestId('list-count')).toHaveTextContent('2');
  });

  describe('broadcaster presets', () => {
    it('adds a preset by name alone, and reads the list again', async () => {
      const seen = serve();
      renderPage();
      const box = within(presetsSection());

      await userEvent.click(await box.findByRole('button', { name: 'إضافة' }));
      await userEvent.type(box.getByLabelText('اسم الجهة'), 'Arryadia HD');
      await userEvent.click(box.getByRole('button', { name: 'حفظ' }));

      await waitFor(() => expect(seen.posts).toEqual([{ name: 'Arryadia HD' }]));
      await waitFor(() => expect(seen.presetReads).toBeGreaterThan(1));
      expect(await screen.findByText('تم الحفظ')).toBeInTheDocument();
    });

    it('adds a preset with a logo uploaded through the media library', async () => {
      const seen = serve();
      server.use(
        mswHttp.post('*/admin/api/media', () =>
          HttpResponse.json(
            envelope({ id: 88, kind: 'image', url: 'https://media.example/ary.webp', bytes: 10, width: 64, height: 64, duration_ms: null }),
            { status: 201 },
          ),
        ),
      );
      renderPage();
      const box = within(presetsSection());

      await userEvent.click(await box.findByRole('button', { name: 'إضافة' }));
      await userEvent.type(box.getByLabelText('اسم الجهة'), 'Arryadia HD');
      await userEvent.upload(box.getByLabelText('رفع شعار'), new File(['logo'], 'logo.png', { type: 'image/png' }));
      await waitFor(() =>
        expect(box.getByTestId('logo-tile-dark').querySelector('img')).toHaveAttribute('src', 'https://media.example/ary.webp'),
      );
      await userEvent.click(box.getByRole('button', { name: 'حفظ' }));

      await waitFor(() => expect(seen.posts).toEqual([{ name: 'Arryadia HD', logo_asset_id: 88 }]));
    });

    it('refuses an empty name without sending', async () => {
      const seen = serve();
      renderPage();
      const box = within(presetsSection());

      await userEvent.click(await box.findByRole('button', { name: 'إضافة' }));
      await userEvent.click(box.getByRole('button', { name: 'حفظ' }));

      expect(await box.findByText('هذا الحقل مطلوب')).toBeInTheDocument();
      expect(seen.posts).toHaveLength(0);
    });

    it('says a name already in the list is taken', async () => {
      serve();
      server.use(
        mswHttp.post('*/admin/api/broadcast-presets', () => HttpResponse.json(refusal('already_exists'), { status: 409 })),
      );
      renderPage();
      const box = within(presetsSection());

      await userEvent.click(await box.findByRole('button', { name: 'إضافة' }));
      await userEvent.type(box.getByLabelText('اسم الجهة'), 'ON Sport 1');
      await userEvent.click(box.getByRole('button', { name: 'حفظ' }));

      expect(await box.findByText('يوجد عنصر بنفس القيمة بالفعل')).toBeInTheDocument();
    });

    it('renames a preset under its version, sending only the name', async () => {
      const seen = serve();
      renderPage();
      const box = within(presetsSection());

      await userEvent.click(await box.findByRole('button', { name: 'تعديل ON Sport 1' }));
      const name = box.getByLabelText('اسم الجهة');
      expect(name).toHaveValue('ON Sport 1');
      await userEvent.clear(name);
      await userEvent.type(name, 'ON Sport 1 HD');
      await userEvent.click(box.getByRole('button', { name: 'حفظ' }));

      await waitFor(() =>
        expect(seen.patches).toEqual([{ id: '3', body: { name: 'ON Sport 1 HD' }, ifMatch: '"p-3-2"' }]),
      );
    });

    it('says the preset changed and reads the list again on 409 edit_conflict', async () => {
      const seen = serve();
      server.use(
        mswHttp.patch('*/admin/api/broadcast-presets/:id', () =>
          HttpResponse.json(refusal('edit_conflict'), { status: 409 }),
        ),
      );
      renderPage();
      const box = within(presetsSection());

      await userEvent.click(await box.findByRole('button', { name: 'تعديل ON Sport 1' }));
      await userEvent.type(box.getByLabelText('اسم الجهة'), ' HD');
      await userEvent.click(box.getByRole('button', { name: 'حفظ' }));

      expect(await box.findByText('عُدّل هذا العنصر من شخص آخر. راجع التغييرات قبل الحفظ')).toBeInTheDocument();
      await waitFor(() => expect(seen.presetReads).toBeGreaterThan(1));
    });

    // A-R1-1: a rename is sent under the version its form opened with, and diffs against the values it
    // opened with. Another editor's save is shown in the conflict dialog, never undone by a retry.
    describe('another editor’s save', () => {
      // Their save: a new logo on ON Sport 1, under a new version.
      const theirs = { ...presets[0], logo: 'https://media.example/on1-new.webp', logo_asset_id: 77, version: '"p-3-9"' };
      const conflictMeta = { changed_by: { kind: 'admin', name: 'سارة' }, changed_at: '2026-12-12T09:30:00Z' };

      /** The first read is the copy the editor opens; every later one carries their save. A rename under any version but theirs is refused. */
      function serveTheirSave(seen: Seen): { reads: () => number } {
        let reads = 0;
        server.use(
          mswHttp.get('*/admin/api/broadcast-presets', () => {
            reads += 1;
            return HttpResponse.json(envelope(reads === 1 ? presets : [theirs, presets[1]]));
          }),
          mswHttp.patch('*/admin/api/broadcast-presets/:id', async ({ request, params }) => {
            const body = (await request.json()) as Record<string, unknown>;
            const ifMatch = request.headers.get('If-Match');
            seen.patches.push({ id: String(params['id']), body, ifMatch });
            return ifMatch === theirs.version
              ? HttpResponse.json(envelope({ ...theirs, ...body, version: '"p-3-10"' }))
              : HttpResponse.json(refusal('edit_conflict', conflictMeta), { status: 409 });
          }),
        );
        return { reads: () => reads };
      }

      async function renameToHd(box: ReturnType<typeof within>): Promise<void> {
        await userEvent.type(box.getByLabelText('اسم الجهة'), ' HD');
        await userEvent.click(box.getByRole('button', { name: 'حفظ' }));
      }

      it('opens the conflict dialog on 409 edit_conflict, and a save after it never undoes their change', async () => {
        const seen = serve();
        serveTheirSave(seen);
        renderPage();
        const box = within(presetsSection());

        await userEvent.click(await box.findByRole('button', { name: 'تعديل ON Sport 1' }));
        await renameToHd(box);

        const dialog = await screen.findByRole('alertdialog', { name: /عدّل سارة هذا العنصر/ });
        await userEvent.click(within(dialog).getByRole('button', { name: 'اعرض التغييرات' }));
        expect(within(dialog).getByTestId('conflict-diff')).toHaveTextContent('الشعار');
        expect(seen.patches).toHaveLength(1);

        // Escape keeps the edits; saving again sends them under the same version, so it is refused again.
        await userEvent.keyboard('{Escape}');
        await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument());
        expect(box.getByLabelText('اسم الجهة')).toHaveValue('ON Sport 1 HD');
        await userEvent.click(box.getByRole('button', { name: 'حفظ' }));

        await screen.findByRole('alertdialog', { name: /عدّل سارة هذا العنصر/ });
        expect(seen.patches).toEqual([
          { id: '3', body: { name: 'ON Sport 1 HD' }, ifMatch: '"p-3-2"' },
          { id: '3', body: { name: 'ON Sport 1 HD' }, ifMatch: '"p-3-2"' },
        ]);
      });

      it('reloads their version into the form and saves under it', async () => {
        const seen = serve();
        serveTheirSave(seen);
        renderPage();
        const box = within(presetsSection());

        await userEvent.click(await box.findByRole('button', { name: 'تعديل ON Sport 1' }));
        await renameToHd(box);
        const dialog = await screen.findByRole('alertdialog', { name: /عدّل سارة هذا العنصر/ });
        await userEvent.click(within(dialog).getByRole('button', { name: 'إعادة التحميل' }));

        await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument());
        expect(box.getByLabelText('اسم الجهة')).toHaveValue('ON Sport 1');
        await renameToHd(box);

        await waitFor(() =>
          expect(seen.patches.at(-1)).toEqual({ id: '3', body: { name: 'ON Sport 1 HD' }, ifMatch: '"p-3-9"' }),
        );
        await waitFor(() => expect(box.queryByLabelText('اسم الجهة')).not.toBeInTheDocument());
      });

      it('drops the edits on «تجاهل تعديلاتي»', async () => {
        const seen = serve();
        serveTheirSave(seen);
        renderPage();
        const box = within(presetsSection());

        await userEvent.click(await box.findByRole('button', { name: 'تعديل ON Sport 1' }));
        await renameToHd(box);
        const dialog = await screen.findByRole('alertdialog', { name: /عدّل سارة هذا العنصر/ });
        await userEvent.click(within(dialog).getByRole('button', { name: 'تجاهل تعديلاتي' }));

        await waitFor(() => expect(box.queryByLabelText('اسم الجهة')).not.toBeInTheDocument());
        expect(box.getByText('ON Sport 1')).toBeInTheDocument();
        expect(seen.patches).toHaveLength(1);
      });

      it('keeps the version the form opened with when the list is read again mid-edit', async () => {
        const seen = serve();
        const { reads } = serveTheirSave(seen);
        renderPage();
        const box = within(presetsSection());

        await userEvent.click(await box.findByRole('button', { name: 'تعديل ON Sport 1' }));
        // Deleting another preset reads the list again while the form is open.
        await userEvent.click(box.getByRole('button', { name: 'حذف STARZPLAY' }));
        await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'حذف' }));
        await waitFor(() => expect(reads()).toBe(2));
        await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument());

        await renameToHd(box);

        await waitFor(() => expect(seen.patches).toHaveLength(1));
        expect(seen.patches[0]).toEqual({ id: '3', body: { name: 'ON Sport 1 HD' }, ifMatch: '"p-3-2"' });
      });
    });

    it('deletes a preset after a destructive confirmation with no phrase, under its version', async () => {
      const seen = serve();
      renderPage();
      const box = within(presetsSection());

      await userEvent.click(await box.findByRole('button', { name: 'حذف STARZPLAY' }));
      const dialog = screen.getByRole('alertdialog');
      expect(within(dialog).queryByRole('textbox')).not.toBeInTheDocument();
      await userEvent.click(within(dialog).getByRole('button', { name: 'حذف' }));

      await waitFor(() => expect(seen.deletes).toEqual([{ id: '4', ifMatch: '"p-4-1"' }]));
      await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument());
    });

    it('sends the version it re-read when the delete is confirmed again after a conflict', async () => {
      const seen = serve();
      let reads = 0;
      server.use(
        mswHttp.get('*/admin/api/broadcast-presets', () => {
          reads += 1;
          // The second read carries the other editor's rename.
          return HttpResponse.json(envelope(reads === 1 ? presets : [presets[0], { ...presets[1], version: '"p-4-7"' }]));
        }),
        mswHttp.delete('*/admin/api/broadcast-presets/:id', ({ request, params }) => {
          seen.deletes.push({ id: String(params['id']), ifMatch: request.headers.get('If-Match') });
          return seen.deletes.length === 1
            ? HttpResponse.json(refusal('edit_conflict'), { status: 409 })
            : HttpResponse.json(envelope(null));
        }),
      );
      renderPage();

      await userEvent.click(await within(presetsSection()).findByRole('button', { name: 'حذف STARZPLAY' }));
      await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'حذف' }));
      expect(await screen.findByText(/عُدّل هذا العنصر من شخص آخر/)).toBeInTheDocument();
      await waitFor(() => expect(reads).toBe(2));

      await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'حذف' }));

      await waitFor(() => expect(seen.deletes.map((entry) => entry.ifMatch)).toEqual(['"p-4-1"', '"p-4-7"']));
      await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument());
    });

    it('closes the confirmation when the preset is already gone', async () => {
      serve();
      server.use(
        mswHttp.delete('*/admin/api/broadcast-presets/:id', () =>
          HttpResponse.json(refusal('broadcast_preset_not_found'), { status: 404 }),
        ),
      );
      renderPage();

      await userEvent.click(await within(presetsSection()).findByRole('button', { name: 'حذف STARZPLAY' }));
      await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'حذف' }));

      expect(await screen.findByText(/هذه الجهة غير موجودة/)).toBeInTheDocument();
      await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument());
    });

    it('keeps the preset when the delete is cancelled', async () => {
      const seen = serve();
      renderPage();

      await userEvent.click(await within(presetsSection()).findByRole('button', { name: 'حذف STARZPLAY' }));
      await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'إلغاء' }));

      expect(seen.deletes).toHaveLength(0);
    });
  });

  describe('hidden channel names', () => {
    it('hides a name and reads the list again', async () => {
      const seen = serve();
      renderPage();
      const box = within(hiddenSection());

      await userEvent.type(await box.findByRole('textbox', { name: 'اسم قناة لإخفائه' }), 'Télé Tchad');
      await userEvent.click(box.getByRole('button', { name: 'إخفاء' }));

      await waitFor(() => expect(seen.hides).toEqual([{ name: 'Télé Tchad' }]));
      await waitFor(() => expect(seen.hiddenReads).toBeGreaterThan(1));
      expect(box.getByRole('textbox', { name: 'اسم قناة لإخفائه' })).toHaveValue('');
    });

    it('sends nothing for a blank name', async () => {
      const seen = serve();
      renderPage();
      const box = within(hiddenSection());

      await userEvent.type(await box.findByRole('textbox', { name: 'اسم قناة لإخفائه' }), '   ');
      await userEvent.click(box.getByRole('button', { name: 'إخفاء' }));

      expect(seen.hides).toHaveLength(0);
    });

    it('shows a hidden name again', async () => {
      const seen = serve();
      renderPage();

      await userEvent.click(await within(hiddenSection()).findByRole('button', { name: 'إظهار beIN 4K' }));

      await waitFor(() => expect(seen.shows).toEqual(['beIN 4K']));
    });
  });

  describe('states', () => {
    it('shows a skeleton in each section while loading', () => {
      server.use(
        mswHttp.get('*/admin/api/broadcast-presets', () => new Promise<never>(() => undefined)),
        mswHttp.get('*/admin/api/hidden-channel-names', () => new Promise<never>(() => undefined)),
      );
      renderPage();

      expect(within(presetsSection()).getAllByTestId('list-skeleton').length).toBeGreaterThan(0);
      expect(within(hiddenSection()).getAllByTestId('list-skeleton').length).toBeGreaterThan(0);
    });

    it('says each list is empty', async () => {
      serve({ presetRows: [], hiddenRows: [] });
      renderPage();

      expect(await within(presetsSection()).findByText('لا جهات بث جاهزة بعد')).toBeInTheDocument();
      expect(await within(hiddenSection()).findByText('لا أسماء مخفية')).toBeInTheDocument();
    });

    it('shows an error with a retry in the section that failed, and only there', async () => {
      const seen = serve();
      let failures = 0;
      server.use(
        mswHttp.get('*/admin/api/broadcast-presets', () => {
          failures += 1;
          return failures === 1
            ? HttpResponse.json(refusal('internal_error'), { status: 500 })
            : HttpResponse.json(envelope(presets));
        }),
      );
      renderPage();
      const box = within(presetsSection());

      expect(await box.findByText('حدث خطأ في الخادم. حاول مرة أخرى بعد قليل')).toBeInTheDocument();
      expect(await within(hiddenSection()).findByText('beIN 4K')).toBeInTheDocument();
      await userEvent.click(box.getByRole('button', { name: 'إعادة المحاولة' }));

      expect(await box.findByText('ON Sport 1')).toBeInTheDocument();
      expect(seen.hiddenReads).toBe(1);
    });
  });
});
