-- Founding Member offer: everyone who registers on or before 31 Dec 2026 (IST) gets Premium free for life.
do $mig$ begin
execute $f$ alter table public.profiles add column if not exists founder boolean not null default (now() < '2027-01-01 00:00:00+05:30'::timestamptz) $f$;
execute $f$
create or replace function public.has_access(uid uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select founder or trial_ends > now() or coalesce(paid_until, 'epoch') > now()
                    from public.profiles where id = uid), false) $$
$f$;
end $mig$;
