import { fireEvent, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';

import { WindowedList } from './WindowedList';

// The merge preview's matches (up to 200) are virtualized (contract admin-screens "Merge tool", T062):
// once a row has a measured height, only the rows in view and a few beyond them are drawn. jsdom has no
// layout, so the row height is given here.

const ROW_HEIGHT = 48;

const items = Array.from({ length: 200 }, (_, index) => ({ id: index + 1 }));

function renderList() {
  return render(
    <WindowedList
      label="المباريات التي تتغير"
      items={items}
      itemKey={(item) => String(item.id)}
      renderItem={(item) => <span>{`مباراة ${item.id}`}</span>}
      testId="window"
    />,
  );
}

describe('WindowedList', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('draws every row until a row has a height, as a screen with no layout gets it', () => {
    renderList();

    expect(screen.getAllByRole('listitem')).toHaveLength(200);
  });

  it('draws only the rows in view, keeping each row’s place in the set', () => {
    vi.spyOn(HTMLElement.prototype, 'getBoundingClientRect').mockReturnValue({ height: ROW_HEIGHT } as DOMRect);
    renderList();

    const rows = screen.getAllByRole('listitem');
    expect(rows.length).toBeLessThan(20);
    expect(rows[0]).toHaveAttribute('aria-posinset', '1');
    expect(rows[0]).toHaveAttribute('aria-setsize', '200');
    expect(screen.queryByText('مباراة 200')).not.toBeInTheDocument();
  });

  it('draws the rows a scroll brings into view', () => {
    vi.spyOn(HTMLElement.prototype, 'getBoundingClientRect').mockReturnValue({ height: ROW_HEIGHT } as DOMRect);
    renderList();

    const viewport = screen.getByTestId('window');
    fireEvent.scroll(viewport, { target: { scrollTop: ROW_HEIGHT * 195 } });

    expect(screen.getByText('مباراة 200')).toBeInTheDocument();
    expect(screen.queryByText('مباراة 1')).not.toBeInTheDocument();
    expect(screen.getAllByRole('listitem').length).toBeLessThan(20);
  });
});
