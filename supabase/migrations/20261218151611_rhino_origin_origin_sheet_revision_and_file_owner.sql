-- Apply before deploying the new wizard. No changes to grants or RLS.
BEGIN;

-- Versions cover all writes, including other clients that omit updated_at.
ALTER TABLE public.origin_sheets
  ADD COLUMN revision uuid NOT NULL DEFAULT gen_random_uuid();

CREATE FUNCTION public.rotate_origin_sheet_revision() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  NEW.revision := gen_random_uuid();
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.rotate_origin_sheet_revision() FROM PUBLIC, anon, authenticated;

-- PostgreSQL runs BEFORE triggers alphabetically. Rotate AFTER
-- guard_origin_sheet_write has compared the old and new verification fields.
CREATE TRIGGER rotate_origin_sheet_revision
  BEFORE INSERT OR UPDATE ON public.origin_sheets
  FOR EACH ROW EXECUTE FUNCTION public.rotate_origin_sheet_revision();

-- user_id controls RLS and becomes NULL on account deletion. Keep the UUID
-- that authenticated the blob prefix independently of that foreign key.
ALTER TABLE public.diseno_files ADD COLUMN storage_owner_id uuid;

-- Leave legacy root paths and already anonymous uploads without proven
-- ownership alone. Never infer an identity from client-supplied path text.
UPDATE public.diseno_files SET storage_owner_id = user_id
WHERE user_id IS NOT NULL
  AND starts_with(blob_pathname, 'diseno/' || user_id::text || '/');

CREATE FUNCTION public.keep_diseno_storage_owner() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.storage_owner_id := NEW.user_id;
  ELSE
    NEW.storage_owner_id := OLD.storage_owner_id;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.keep_diseno_storage_owner() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER keep_diseno_storage_owner
  BEFORE INSERT OR UPDATE ON public.diseno_files
  FOR EACH ROW EXECUTE FUNCTION public.keep_diseno_storage_owner();

ALTER TABLE public.diseno_files ADD CONSTRAINT diseno_files_storage_owner_prefix
  CHECK (starts_with(blob_pathname, 'diseno/' || storage_owner_id::text || '/'));

NOTIFY pgrst, 'reload schema';
COMMIT;
;
