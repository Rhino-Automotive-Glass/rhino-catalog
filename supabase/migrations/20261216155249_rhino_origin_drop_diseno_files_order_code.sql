-- diseno_files: drop order_code
--
-- The column was created with the table but no code ever filled it in: the
-- upload flow had an orderCode option that no caller passed. On 2026-12-16
-- production had 1 row, with order_code NULL, and no view, function or
-- policy referred to the column. The app stopped reading and writing it in
-- the same pull request, deployed before this migration ran.

ALTER TABLE public.diseno_files DROP COLUMN IF EXISTS order_code;
;
