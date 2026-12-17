-- origin_sheets: evaluate auth.uid() and the role level once per statement
--
-- Supabase's advisor (auth_rls_initplan) flagged the INSERT and DELETE
-- policies: they called auth.uid() and current_user_hierarchy_level()
-- directly, so Postgres ran them once per row. Wrapped in a scalar
-- sub-select, each runs once per statement, as in the other origin_sheets
-- policies.
--
-- Same rules, names and roles. ALTER POLICY changes the expressions in
-- place, so there is no moment without a policy.

ALTER POLICY "Editors and above can insert own origin sheets"
  ON public.origin_sheets
  WITH CHECK (
    (SELECT auth.uid()) = user_id
    AND (SELECT public.current_user_hierarchy_level()) >= 60
  );

ALTER POLICY "Editors can delete own sheets and admins can delete any"
  ON public.origin_sheets
  USING (
    (
      (SELECT auth.uid()) = user_id
      AND (SELECT public.current_user_hierarchy_level()) >= 60
    )
    OR (SELECT public.current_user_hierarchy_level()) >= 80
  );
;
