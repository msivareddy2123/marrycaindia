do $mig$ begin
execute $f$ drop policy if exists messages_insert on public.messages $f$;
execute $f$ create policy messages_insert on public.messages for insert to authenticated with check (
  from_id = auth.uid()
  and public.is_connected(from_id, to_id) and not public.blocked_either(from_id, to_id)
) $f$;
execute $f$ notify pgrst, 'reload schema' $f$;
end $mig$;
