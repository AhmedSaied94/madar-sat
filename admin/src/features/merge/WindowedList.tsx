import { useLayoutEffect, useRef, useState, type ReactElement, type ReactNode } from 'react';

// A list that draws only the rows in view (the merge preview's matches: up to 200, contract
// admin-screens "Merge tool"). Rows share one height, measured from the first row drawn, so nothing
// here hard-codes a size. Until that measure exists (the first paint, or a test DOM with no layout)
// every row is drawn, which is also what a screen reader gets: each row keeps its position in the set.

/** Rows in view at once, and drawn beyond each edge so a fast scroll never shows a gap. */
const VISIBLE_ROWS = 5;
const OVERSCAN_ROWS = 4;

interface WindowedListProps<Item> {
  label: string;
  items: readonly Item[];
  itemKey: (item: Item) => string;
  renderItem: (item: Item) => ReactNode;
  testId?: string;
}

export function WindowedList<Item>({ label, items, itemKey, renderItem, testId }: WindowedListProps<Item>): ReactElement {
  const [rowHeight, setRowHeight] = useState(0);
  const [scrollTop, setScrollTop] = useState(0);
  const firstRow = useRef<HTMLLIElement>(null);

  useLayoutEffect(() => {
    if (rowHeight > 0) return;
    const measured = firstRow.current?.getBoundingClientRect().height ?? 0;
    if (measured > 0) setRowHeight(measured);
  }, [rowHeight, items.length]);

  const windowed = rowHeight > 0 && items.length > VISIBLE_ROWS;
  const first = windowed ? Math.max(0, Math.floor(scrollTop / rowHeight) - OVERSCAN_ROWS) : 0;
  const last = windowed ? Math.min(items.length, Math.ceil(scrollTop / rowHeight) + VISIBLE_ROWS + OVERSCAN_ROWS) : items.length;

  return (
    <div
      data-testid={testId}
      onScroll={windowed ? (event) => setScrollTop(event.currentTarget.scrollTop) : undefined}
      className={windowed ? 'overflow-y-auto overscroll-contain' : undefined}
      style={windowed ? { height: VISIBLE_ROWS * rowHeight } : undefined}
    >
      <ul
        aria-label={label}
        className="relative"
        style={windowed ? { height: items.length * rowHeight } : undefined}
      >
        {items.slice(first, last).map((item, offset) => {
          const index = first + offset;
          return (
            <li
              key={itemKey(item)}
              ref={index === 0 ? firstRow : undefined}
              aria-setsize={items.length}
              aria-posinset={index + 1}
              className={windowed ? 'absolute inset-x-0' : undefined}
              style={windowed ? { top: index * rowHeight, height: rowHeight } : undefined}
            >
              {renderItem(item)}
            </li>
          );
        })}
      </ul>
    </div>
  );
}
