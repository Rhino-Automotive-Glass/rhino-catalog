-- diseno_files: only editors register uploads, and only for their own blobs
--
-- Before: the INSERT policy only checked user_id = auth.uid(), with no role,
-- and DELETE /api/upload/[id] deleted whatever blob_url the row named, using
-- the Blob store's read-write token. Any signed-in account could insert a row
-- naming someone else's blob (through the Data API or /api/upload/complete)
-- and then have the server delete that blob.
--
-- After:
--   * INSERT and DELETE need hierarchy level >= 60 (editor and above), the
--     same level /api/upload and origin_sheets INSERT require. Admins keep
--     their orphaned-file policies from 20260919.
--   * A new row's blob_pathname must sit under diseno/<user_id>/. The app
--     now uploads to that prefix and deletes by blob_pathname, so a row can
--     only point the delete route at its own uploader's blobs.
--     NOT VALID: rows from before this change (blobs at the store root) stay
--     as they are; the app no longer deletes those blobs, only their rows.
--     A NULL user_id (account deleted, ON DELETE SET NULL) passes the check.
--   * Policies name their role (TO authenticated) and call auth.uid() once
--     per statement.
--
-- Order: deploy the app change from the same pull request first. Clients
-- still running the old upload code put files at the store root, and their
-- inserts would fail the new check.


ALTER TABLE public.diseno_files
  ADD CONSTRAINT diseno_files_blob_pathname_owner_prefix
  CHECK (starts_with(blob_pathname, 'diseno/' || user_id::text || '/'))
  NOT VALID;

DROP POLICY IF EXISTS "Users can insert own files" ON public.diseno_files;
DROP POLICY IF EXISTS "Editors can insert own files" ON public.diseno_files;
CREATE POLICY "Editors can insert own files"
  ON public.diseno_files
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (SELECT auth.uid()) = user_id
    AND (SELECT public.current_user_hierarchy_level()) >= 60
  );

DROP POLICY IF EXISTS "Users can delete own files" ON public.diseno_files;
DROP POLICY IF EXISTS "Editors can delete own files" ON public.diseno_files;
CREATE POLICY "Editors can delete own files"
  ON public.diseno_files
  FOR DELETE
  TO authenticated
  USING (
    (SELECT auth.uid()) = user_id
    AND (SELECT public.current_user_hierarchy_level()) >= 60
  );

DROP POLICY IF EXISTS "Users can view own files" ON public.diseno_files;
CREATE POLICY "Users can view own files"
  ON public.diseno_files
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) = user_id);
;
