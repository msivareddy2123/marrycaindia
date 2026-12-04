do $mig$ begin
execute $f$ alter table public.interests add column if not exists note text not null default '' $f$;
execute $f$ grant insert (from_id, to_id, note) on public.interests to authenticated $f$;
execute $f$ notify pgrst, 'reload schema' $f$;
end $mig$;
