import type { ReactElement } from 'react';

import { lists as copy } from '../../i18n/ar';
import { HiddenNamesSection } from './HiddenNamesSection';
import { PresetsSection } from './PresetsSection';

// A11 Lists (admin board "Lists", contract admin-screens "A11 Lists"): two boxes side by side, the
// broadcaster presets first and the hidden channel names beside them, each loading on its own. The two
// boxes share the row's height, as the board draws them.

export function ListsPage(): ReactElement {
  return (
    <div className="flex min-w-0 flex-1 flex-col gap-4">
      <div className="min-w-0">
        <h1 className="heading-1 text-text-primary">{copy.title}</h1>
        <p className="text-caption text-text-secondary">{copy.subtitle}</p>
      </div>
      <div className="grid gap-4 lg:grid-cols-2">
        <PresetsSection />
        <HiddenNamesSection />
      </div>
    </div>
  );
}
