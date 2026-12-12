import { zodResolver } from '@hookform/resolvers/zod';
import { useState, type ReactElement } from 'react';
import { useForm, type Resolver } from 'react-hook-form';
import { z } from 'zod';

import { ApiError, NETWORK_ERROR } from '../../api/http';
import { Button } from '../../components/Button/Button';
import { Field } from '../../components/Field/Field';
import { LogoField } from '../../components/LogoField/LogoField';
import { copyForErrorCode, lists, logoPreview, validation } from '../../i18n/ar';
import { uploadAsset } from '../../lib/media';
import '../../lib/validation';

// A11's small form for one broadcaster preset: the name, and an optional logo uploaded through the
// media library first so a lost save never leaves a half-written row. Used to add and to rename.

const copy = lists.presets;

/** `Name120` (contract admin-api "Broadcaster presets"); the server also screens card-sharing labels. */
const NAME_MAX = 120;

const formSchema = z.object({
  name: z.string().trim().min(1, validation.required).max(NAME_MAX, validation.tooLong),
  logoAssetId: z.number().nullable(),
  logoUrl: z.string().nullable(),
});

export type PresetDraft = z.infer<typeof formSchema>;

export const emptyPresetDraft = (): PresetDraft => ({ name: '', logoAssetId: null, logoUrl: null });

interface PresetFormProps {
  initial: PresetDraft;
  /** Resolves when saved; a refusal is shown in the form, which stays open. */
  onSubmit: (draft: PresetDraft) => Promise<void>;
  onCancel: () => void;
}

export function PresetForm({ initial, onSubmit, onCancel }: PresetFormProps): ReactElement {
  const { register, handleSubmit, formState, setValue, watch } = useForm<PresetDraft>({
    resolver: zodResolver(formSchema) as Resolver<PresetDraft>,
    defaultValues: initial,
    mode: 'onSubmit',
  });
  const [failure, setFailure] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const describe = (error: unknown): string =>
    copyForErrorCode(error instanceof ApiError ? error.code : NETWORK_ERROR);

  async function upload(file: File): Promise<void> {
    setFailure(null);
    try {
      const asset = await uploadAsset(file, 'image');
      setValue('logoAssetId', asset.id, { shouldDirty: true });
      setValue('logoUrl', asset.url, { shouldDirty: true });
    } catch (error) {
      setFailure(describe(error));
    }
  }

  async function submit(draft: PresetDraft): Promise<void> {
    setFailure(null);
    setSaving(true);
    try {
      await onSubmit(draft);
    } catch (error) {
      setFailure(describe(error));
    } finally {
      setSaving(false);
    }
  }

  return (
    <form
      noValidate
      onSubmit={(event) => void handleSubmit(submit)(event)}
      className="flex flex-col gap-3 rounded-lg bg-bg p-3 ring-1 ring-inset ring-divider-strong"
    >
      <Field label={copy.name} autoComplete="off" error={formState.errors.name?.message} {...register('name')} />
      <LogoField
        label={copy.logo}
        darkLabel={logoPreview.onDark}
        lightLabel={logoPreview.onLight}
        uploadLabel={copy.logoUpload}
        url={watch('logoUrl')}
        onUpload={(file) => void upload(file)}
      />
      {failure !== null ? (
        <p role="alert" className="text-caption text-error">
          {failure}
        </p>
      ) : null}
      <div className="flex items-center gap-2">
        <Button variant="ghost" size="sm" onClick={onCancel} disabled={saving}>
          {copy.cancel}
        </Button>
        <span className="flex-1" />
        <Button type="submit" variant="primary" size="sm" loading={saving}>
          {copy.save}
        </Button>
      </div>
    </form>
  );
}
