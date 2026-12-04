-- CreditFlow — account self-deletion
--
-- Deleting a row from `auth.users` needs privileges the anon/authenticated roles
-- do not have. This SECURITY DEFINER function runs as its owner and deletes only
-- the caller's own auth user; every table references auth.users with
-- `on delete cascade`, so the profile, parties, entries and business rows go
-- with it.
--
-- Apply with the Supabase SQL editor, or `supabase db push`.
-- Idempotent: re-running replaces the function.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  caller uuid := auth.uid();
begin
  if caller is null then
    raise exception 'not authenticated';
  end if;

  delete from auth.users where id = caller;
end;
$$;

revoke all on function public.delete_my_account() from public;
revoke all on function public.delete_my_account() from anon;
grant execute on function public.delete_my_account() to authenticated;
