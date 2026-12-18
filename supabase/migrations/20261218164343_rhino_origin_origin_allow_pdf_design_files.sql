-- Allow PDF attachments in the design step without changing file permissions.
ALTER TABLE public.diseno_files
  DROP CONSTRAINT diseno_files_file_type_check,
  ADD CONSTRAINT diseno_files_file_type_check
    CHECK (file_type IN ('image', 'text', 'cad', 'pdf'));
;
