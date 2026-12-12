import { screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { http, HttpResponse } from 'msw';
import type { ReactElement, ReactNode } from 'react';
import { createMemoryRouter, RouterProvider } from 'react-router-dom';
import { describe, expect, it } from 'vitest';

import { ToastProvider } from '../components/Toast/Toast';
import { SessionProvider } from '../features/auth/session';
import { renderRtl } from '../test/render';
import { server } from '../test/server';
import { appRoutes } from './App';

function Providers({ children }: { children: ReactNode }): ReactElement {
  return (
    <SessionProvider>
      <ToastProvider>{children}</ToastProvider>
    </SessionProvider>
  );
}

const loginOk = () =>
  HttpResponse.json({
    success: true,
    data: {
      access_token: 'header.payload.signature',
      token_type: 'Bearer',
      expires_in: 900,
      admin: { id: 1, email: 'admin@example.com', name: 'محمد علي', role: 'admin' },
    },
    error: null,
    meta: {},
  });

/** The app's own routes in a memory data router (A4 needs `useBlocker`, which a data router provides). */
function renderApp(route: string) {
  return renderRtl(<RouterProvider router={createMemoryRouter(appRoutes, { initialEntries: [route] })} />, {
    withRouter: false,
    wrapper: Providers,
  });
}

async function signIn(): Promise<void> {
  await userEvent.type(await screen.findByLabelText('البريد الإلكتروني'), 'admin@example.com');
  await userEvent.type(screen.getByLabelText('كلمة المرور'), 'correct-horse');
  await userEvent.click(screen.getByRole('button', { name: 'دخول' }));
}

describe('App routes', () => {
  it('sends a visitor without a session to /login', async () => {
    renderApp('/matches');

    expect(await screen.findByRole('heading', { name: 'سجل دخول للوحة التحكم' })).toBeInTheDocument();
    expect(screen.queryByRole('navigation', { name: 'القائمة الرئيسية' })).not.toBeInTheDocument();
  });

  it('keeps A4 behind the session guard too', async () => {
    renderApp('/matches/new');

    expect(await screen.findByRole('heading', { name: 'سجل دخول للوحة التحكم' })).toBeInTheDocument();
  });

  it('waits for the refresh cookie on a reload, and stays on the page instead of going to /login', async () => {
    server.use(http.post('*/admin/api/auth/refresh', loginOk));
    renderApp('/matches');

    // Before the restore settles the guard waits; it never shows the login form.
    expect(screen.getByText('جارٍ استعادة الجلسة')).toHaveAttribute('role', 'status');
    expect(screen.queryByRole('heading', { name: 'سجل دخول للوحة التحكم' })).not.toBeInTheDocument();

    const nav = await screen.findByRole('navigation', { name: 'القائمة الرئيسية' });
    expect(nav).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /المباريات/ })).toHaveAttribute('aria-current', 'page');
  });

  it('opens the A3 screen on /matches after login, and returns to /login on logout', async () => {
    server.use(http.post('*/admin/api/auth/login', loginOk));
    renderApp('/matches');

    await signIn();

    const nav = await screen.findByRole('navigation', { name: 'القائمة الرئيسية' });
    expect(nav).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /المباريات/ })).toHaveAttribute('aria-current', 'page');
    expect(screen.getByRole('banner')).toHaveTextContent('محمد علي');

    await userEvent.click(screen.getByRole('button', { name: 'تسجيل الخروج' }));
    expect(screen.getByRole('heading', { name: 'سجل دخول للوحة التحكم' })).toBeInTheDocument();
  });

  it('shows the placeholder on a section planned for V2', async () => {
    server.use(http.post('*/admin/api/auth/login', loginOk));
    renderApp('/reports');

    await signIn();

    expect(await screen.findByRole('heading', { name: 'هذا القسم قيد البناء' })).toBeInTheDocument();
  });

  // O8 (T061): A12 is not built, so /feeds is an unknown address, not a section on its way.
  it('has no route for /feeds: it reads as a page that does not exist', async () => {
    server.use(http.post('*/admin/api/auth/login', loginOk));
    renderApp('/feeds');

    await signIn();

    expect(await screen.findByRole('heading', { name: 'هذه الصفحة غير موجودة' })).toBeInTheDocument();
    expect(screen.queryByRole('heading', { name: 'هذا القسم قيد البناء' })).not.toBeInTheDocument();
    expect(within(screen.getByRole('main')).getByRole('link', { name: 'لوحة المتابعة' })).toHaveAttribute('href', '/');
  });

  it('declares no feeds route', () => {
    const paths = appRoutes.flatMap((route) => [route.path, ...(route.children ?? []).map((child) => child.path)]);
    expect(paths).not.toContain('feeds');
    expect(paths).toContain('lists');
  });

  it('clears the query cache on sign-out, so a second editor never sees the first one’s data', async () => {
    server.use(http.post('*/admin/api/auth/login', loginOk));
    const { queryClient } = renderApp('/matches');

    await signIn();
    await screen.findByRole('navigation', { name: 'القائمة الرئيسية' });
    await waitFor(() => expect(queryClient.getQueryCache().getAll().length).toBeGreaterThan(0));

    await userEvent.click(screen.getByRole('button', { name: 'تسجيل الخروج' }));

    // The cached matches, lists and their versions go with the session (A-R2-10).
    await waitFor(() => expect(queryClient.getQueryCache().getAll()).toHaveLength(0));
  });
});

// D6's three screens reach the router (contract admin-screens "Routes and roles"). Until now they
// showed `ComingSoon`; an editor's direct address gets the shared not-permitted state instead.
describe('the D6 routes', () => {
  const envelope = (data: unknown, meta: Record<string, unknown> = {}): Record<string, unknown> => ({
    success: true,
    data,
    error: null,
    meta,
  });

  const loginAs = (role: 'admin' | 'editor') => () =>
    HttpResponse.json({
      success: true,
      data: {
        access_token: 'header.payload.signature',
        token_type: 'Bearer',
        expires_in: 900,
        admin: { id: 1, email: 'admin@example.com', name: 'محمد علي', role },
      },
      error: null,
      meta: {},
    });

  /** The three lists a screen may read on arrival, each empty. */
  function serveEmptyLists(): void {
    server.use(
      http.get('*/admin/api/notifications', () => HttpResponse.json(envelope([], { next_cursor: null }))),
      http.get('*/admin/api/users', () => HttpResponse.json(envelope([]))),
      http.get('*/admin/api/audit', () => HttpResponse.json(envelope([], { next_cursor: null }))),
    );
  }

  it('opens A15 on /notifications as an admin', async () => {
    serveEmptyLists();
    server.use(http.post('*/admin/api/auth/login', loginAs('admin')));
    renderApp('/notifications');

    await signIn();

    expect(await screen.findByRole('heading', { name: 'الإشعارات' })).toBeInTheDocument();
    expect(screen.getByRole('heading', { name: 'إعلان جديد' })).toBeInTheDocument();
    expect(screen.queryByRole('heading', { name: 'هذا القسم قيد البناء' })).not.toBeInTheDocument();
  });

  it('opens A16 on /users as an admin', async () => {
    serveEmptyLists();
    server.use(http.post('*/admin/api/auth/login', loginAs('admin')));
    renderApp('/users');

    await signIn();

    expect(await screen.findByRole('heading', { name: 'المستخدمون' })).toBeInTheDocument();
  });

  it('opens A17 on /audit as an admin', async () => {
    serveEmptyLists();
    server.use(http.post('*/admin/api/auth/login', loginAs('admin')));
    renderApp('/audit');

    await signIn();

    expect(await screen.findByRole('heading', { name: 'سجل التغييرات' })).toBeInTheDocument();
  });

  it('keeps A15 readable for an editor but hides the composer from them', async () => {
    serveEmptyLists();
    server.use(http.post('*/admin/api/auth/login', loginAs('editor')));
    renderApp('/notifications');

    await signIn();

    expect(await screen.findByRole('heading', { name: 'الإشعارات' })).toBeInTheDocument();
    expect(screen.queryByRole('heading', { name: 'إعلان جديد' })).not.toBeInTheDocument();
  });

  it('shows not-permitted to an editor on a direct address to A16', async () => {
    serveEmptyLists();
    server.use(http.post('*/admin/api/auth/login', loginAs('editor')));
    renderApp('/users');

    await signIn();

    expect(await screen.findByText('صلاحيتك لا تسمح بهذا الإجراء')).toBeInTheDocument();
    expect(screen.queryByRole('table')).not.toBeInTheDocument();
  });

  it('shows not-permitted to an editor on a direct address to A17', async () => {
    serveEmptyLists();
    server.use(http.post('*/admin/api/auth/login', loginAs('editor')));
    renderApp('/audit');

    await signIn();

    expect(await screen.findByText('صلاحيتك لا تسمح بهذا الإجراء')).toBeInTheDocument();
  });
});
