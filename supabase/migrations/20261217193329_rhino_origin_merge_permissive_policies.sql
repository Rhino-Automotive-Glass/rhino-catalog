-- One permissive policy per action on diseno_files and origin_sheets
--
-- Supabase's advisor (multiple_permissive_policies) flagged diseno_files
-- SELECT and DELETE (two policies each) and origin_sheets UPDATE (three).
-- Postgres evaluates every permissive policy for every row; one policy whose
-- expression ORs the same conditions gives the same answer once.
--
-- origin_sheets UPDATE: unchanged rules. USING and WITH CHECK are each the
-- OR of the three old policies' expressions:
--   * editors and above, their own sheets (was "Editors can update own sheets")
--   * QA (level 50-59), any sheet; the guard_origin_sheet_write trigger lets
--     QA change only metadata.verificadoPor (was "QA can verify any sheet")
--   * admins, any sheet (was "Admins can update any sheet")
--
-- diseno_files SELECT and DELETE: one deliberate change. Admins could only
-- see and delete files whose uploader's account was deleted (user_id NULL).
-- Now they see and delete any file, as they can any sheet: when an admin
-- deletes another user's sheet, the app removes the sheet's files too (see
-- discardFiles in src/lib/upload/uploader.ts), and before this those files
-- stayed forever. Uploaders still see and delete their own (editors and
-- above to delete). DELETE /api/upload/[id] still keeps files a saved sheet
-- links to, and only deletes a blob under its uploader's prefix.

-- diseno_files SELECT
DROP POLICY IF EXISTS "Users can view own files" ON public.diseno_files;
DROP POLICY IF EXISTS "Admins can view orphaned files" ON public.diseno_files;
DROP POLICY IF EXISTS "Uploaders and admins can view files" ON public.diseno_files;
CREATE POLICY "Uploaders and admins can view files"
  ON public.diseno_files
  FOR SELECT
  TO authenticated
  USING (
    (SELECT auth.uid()) = user_id
    OR (SELECT public.current_user_hierarchy_level()) >= 80
  );

-- diseno_files DELETE
DROP POLICY IF EXISTS "Editors can delete own files" ON public.diseno_files;
DROP POLICY IF EXISTS "Admins can delete orphaned files" ON public.diseno_files;
DROP POLICY IF EXISTS "Editors delete own files, admins delete any" ON public.diseno_files;
CREATE POLICY "Editors delete own files, admins delete any"
  ON public.diseno_files
  FOR DELETE
  TO authenticated
  USING (
    (
      (SELECT auth.uid()) = user_id
      AND (SELECT public.current_user_hierarchy_level()) >= 60
    )
    OR (SELECT public.current_user_hierarchy_level()) >= 80
  );

-- origin_sheets UPDATE
DROP POLICY IF EXISTS "Editors can update own sheets" ON public.origin_sheets;
DROP POLICY IF EXISTS "QA can verify any sheet" ON public.origin_sheets;
DROP POLICY IF EXISTS "Admins can update any sheet" ON public.origin_sheets;
DROP POLICY IF EXISTS "Editors update own, QA verifies, admins update any" ON public.origin_sheets;
CREATE POLICY "Editors update own, QA verifies, admins update any"
  ON public.origin_sheets
  FOR UPDATE
  TO authenticated
  USING (
    (
      (SELECT auth.uid()) = user_id
      AND (SELECT public.current_user_hierarchy_level()) >= 60
    )
    OR (
      (SELECT public.current_user_hierarchy_level()) >= 50
      AND (SELECT public.current_user_hierarchy_level()) < 60
    )
    OR (SELECT public.current_user_hierarchy_level()) >= 80
  )
  WITH CHECK (
    (
      (SELECT auth.uid()) = user_id
      AND (SELECT public.current_user_hierarchy_level()) >= 60
    )
    OR (
      (SELECT public.current_user_hierarchy_level()) >= 50
      AND (SELECT public.current_user_hierarchy_level()) < 60
    )
    OR (SELECT public.current_user_hierarchy_level()) >= 80
  );
;
