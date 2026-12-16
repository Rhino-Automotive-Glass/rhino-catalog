-- origin_sheets: editors update only their own sheets; only QA and admins verify
--
-- Before (20260209_update_origin_sheets_rls.sql) the UPDATE policy was
--     (owner AND level >= 60) OR level >= 50
-- Editors are level 60, so every editor passed the second branch and could
-- rewrite any sheet. WITH CHECK did not pin user_id either: an editor could
-- move someone else's sheet to themselves and then delete it under the owner
-- rule of the DELETE policy, which is otherwise admin-only. And "Creado por"
-- and "Verificado por" live in data->metadata, written by the browser, so any
-- editor could mark a sheet as verified by anyone.
--
-- Levels (public.roles): viewer 10, approver 40, QA 50, editor 60, admin 80,
-- super_admin 100. Matches src/lib/rbac/permissions.ts: editors edit their
-- own sheets, admins edit any, QA and admins verify.
--
-- After:
--   UPDATE policies
--     "Editors can update own sheets"   level >= 60, own sheets
--     "Admins can update any sheet"     level >= 80
--     "QA can verify any sheet"         level 50-59; the trigger lets them
--                                       change only metadata.verificadoPor
--   Trigger guard_origin_sheet_write, BEFORE INSERT OR UPDATE, for API
--   callers (auth.uid() set):
--     * user_id never changes.
--     * metadata.creadoPor is the inserting user's email and then stays.
--     * metadata.verificadoPor is set only by QA or admins, only in an update
--       that changes nothing else, and always to the caller's email. Any
--       other change clears it: an edited sheet needs verifying again, which
--       is what the app already does when it saves an edit.
--   SELECT (>= 10), INSERT (own, >= 60) and DELETE (own >= 60, any >= 80)
--   are unchanged. With user_id fixed, the DELETE owner rule can no longer
--   be reached by moving a sheet.
--
-- Not guarded: the service role and SQL editor (no auth.uid()), and the
-- ON DELETE SET NULL from auth.users (a nested trigger), so deleting an
-- account still keeps its sheets, unchanged apart from user_id.
--
-- The app needs no change: its insert, edit, verify and unverify writes
-- already fit these rules. Safe to apply before or after any deploy.


-- --------------------------------------------
-- UPDATE policies
-- --------------------------------------------
DROP POLICY IF EXISTS "Editors can update own sheets and QA can update any" ON public.origin_sheets;

DROP POLICY IF EXISTS "Editors can update own sheets" ON public.origin_sheets;
CREATE POLICY "Editors can update own sheets"
  ON public.origin_sheets
  FOR UPDATE
  TO authenticated
  USING (
    (SELECT auth.uid()) = user_id
    AND (SELECT public.current_user_hierarchy_level()) >= 60
  )
  WITH CHECK (
    (SELECT auth.uid()) = user_id
    AND (SELECT public.current_user_hierarchy_level()) >= 60
  );

DROP POLICY IF EXISTS "Admins can update any sheet" ON public.origin_sheets;
CREATE POLICY "Admins can update any sheet"
  ON public.origin_sheets
  FOR UPDATE
  TO authenticated
  USING ((SELECT public.current_user_hierarchy_level()) >= 80)
  WITH CHECK ((SELECT public.current_user_hierarchy_level()) >= 80);

DROP POLICY IF EXISTS "QA can verify any sheet" ON public.origin_sheets;
CREATE POLICY "QA can verify any sheet"
  ON public.origin_sheets
  FOR UPDATE
  TO authenticated
  USING (
    (SELECT public.current_user_hierarchy_level()) >= 50
    AND (SELECT public.current_user_hierarchy_level()) < 60
  )
  WITH CHECK (
    (SELECT public.current_user_hierarchy_level()) >= 50
    AND (SELECT public.current_user_hierarchy_level()) < 60
  );

-- --------------------------------------------
-- Column guard: owner, creator, verification
-- --------------------------------------------
CREATE OR REPLACE FUNCTION public.guard_origin_sheet_write()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  actor_email text;
  actor_level integer;
  is_qa boolean;
  can_verify boolean;
  old_meta jsonb;
  new_meta jsonb;
  old_verifier jsonb;
  new_verifier jsonb;
  only_verification boolean;
BEGIN
  -- Not an API user (service role, SQL editor), or the foreign key's
  -- ON DELETE SET NULL after an account is deleted: that update runs inside
  -- the foreign key's own trigger, so the depth is above 1 even when the
  -- deletion came from a signed-in session.
  IF auth.uid() IS NULL OR pg_trigger_depth() > 1 THEN
    RETURN NEW;
  END IF;

  actor_email := coalesce(auth.jwt() ->> 'email', 'Usuario desconocido');

  new_meta := CASE WHEN jsonb_typeof(NEW.data -> 'metadata') = 'object'
                   THEN NEW.data -> 'metadata' ELSE '{}'::jsonb END;

  IF TG_OP = 'INSERT' THEN
    -- Creator and verification are the database's to set, not the browser's.
    NEW.data := jsonb_set(
      NEW.data, '{metadata}',
      new_meta || jsonb_build_object('creadoPor', actor_email, 'verificadoPor', NULL)
    );
    RETURN NEW;
  END IF;

  IF NEW.user_id IS DISTINCT FROM OLD.user_id THEN
    RAISE EXCEPTION 'origin_sheets.user_id cannot be changed'
      USING ERRCODE = '42501';
  END IF;

  actor_level := public.current_user_hierarchy_level();
  is_qa := actor_level >= 50 AND actor_level < 60;
  can_verify := is_qa OR actor_level >= 80;

  old_meta := CASE WHEN jsonb_typeof(OLD.data -> 'metadata') = 'object'
                   THEN OLD.data -> 'metadata' ELSE '{}'::jsonb END;
  old_verifier := coalesce(old_meta -> 'verificadoPor', 'null'::jsonb);
  new_verifier := coalesce(new_meta -> 'verificadoPor', 'null'::jsonb);

  -- The creator stays what it was.
  new_meta := new_meta - 'creadoPor';
  IF old_meta ? 'creadoPor' THEN
    new_meta := new_meta || jsonb_build_object('creadoPor', old_meta -> 'creadoPor');
  END IF;

  -- Does the update change anything besides verificadoPor and updated_at?
  only_verification :=
        (to_jsonb(NEW) - 'updated_at' - 'data') IS NOT DISTINCT FROM (to_jsonb(OLD) - 'updated_at' - 'data')
    AND (NEW.data - 'metadata') IS NOT DISTINCT FROM (OLD.data - 'metadata')
    AND (new_meta - 'verificadoPor') IS NOT DISTINCT FROM (old_meta - 'verificadoPor');

  IF only_verification THEN
    IF new_verifier IS DISTINCT FROM old_verifier THEN
      IF NOT can_verify THEN
        RAISE EXCEPTION 'Only QA and admins can verify origin sheets'
          USING ERRCODE = '42501';
      END IF;
      IF new_verifier <> 'null'::jsonb THEN
        -- The verifier is whoever is signed in, not what the browser wrote.
        new_meta := new_meta || jsonb_build_object('verificadoPor', actor_email);
      END IF;
    END IF;
  ELSE
    IF is_qa THEN
      RAISE EXCEPTION 'QA can only verify origin sheets, not edit them'
        USING ERRCODE = '42501';
    END IF;
    IF new_verifier IS DISTINCT FROM old_verifier AND new_verifier <> 'null'::jsonb THEN
      RAISE EXCEPTION 'Verify an origin sheet in its own update, without other changes'
        USING ERRCODE = '42501';
    END IF;
    -- An edited sheet needs verifying again.
    new_meta := new_meta || jsonb_build_object('verificadoPor', NULL);
  END IF;

  NEW.data := jsonb_set(NEW.data, '{metadata}', new_meta);
  RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.guard_origin_sheet_write() IS
  'origin_sheets column guard: user_id fixed, creadoPor set on insert, verificadoPor only by QA/admins in its own update. See 20261216064205.';

-- Trigger functions cannot be called directly; keep the grants closed anyway.
REVOKE ALL ON FUNCTION public.guard_origin_sheet_write() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS guard_origin_sheet_write ON public.origin_sheets;
CREATE TRIGGER guard_origin_sheet_write
  BEFORE INSERT OR UPDATE ON public.origin_sheets
  FOR EACH ROW EXECUTE FUNCTION public.guard_origin_sheet_write();
;
