-- CreditFlow — initial cloud schema
--
-- Apply with the Supabase SQL editor, or `supabase db push` if the CLI is set up.
-- Safe to run more than once: every statement is idempotent.
--
-- Design notes
--  * Primary keys are client-generated UUIDs, so the same record has one identity
--    in SQLite and in Postgres and an upload can be retried without duplicating.
--  * Deletes are soft (`deleted_at`) so other devices can observe them; a hard
--    DELETE would be invisible to a pull that only reads changed rows.
--  * `updated_at` is set by the client, because it is the conflict-resolution
--    stamp shared by every device. The server never overwrites it.
--  * Every private table has RLS enabled with explicit SELECT/INSERT/UPDATE/
--    DELETE policies keyed on auth.uid(). Anonymous access is revoked.

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------- tables ----

create table if not exists public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  full_name     text not null default '',
  business_name text,
  phone         text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table if not exists public.businesses (
  id         uuid primary key,
  owner_id   uuid not null references auth.users (id) on delete cascade,
  name       text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.business_members (
  id          uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses (id) on delete cascade,
  user_id     uuid not null references auth.users (id) on delete cascade,
  role        text not null default 'member'
                check (role in ('owner', 'admin', 'member')),
  created_at  timestamptz not null default now(),
  unique (business_id, user_id)
);

create table if not exists public.customers (
  id          uuid primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  business_id uuid references public.businesses (id) on delete set null,
  name        text not null,
  phone       text,
  address     text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);

create table if not exists public.transactions (
  id          uuid primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  customer_id uuid not null references public.customers (id) on delete cascade,
  type        text not null check (type in ('credit', 'debit')),
  amount      bigint not null check (amount > 0),
  note        text,
  date        date not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);

-- --------------------------------------------------------------- indexes ----

create index if not exists customers_user_updated_idx
  on public.customers (user_id, updated_at);

create index if not exists customers_business_idx
  on public.customers (business_id);

create index if not exists transactions_user_updated_idx
  on public.transactions (user_id, updated_at);

create index if not exists transactions_customer_idx
  on public.transactions (customer_id);

create index if not exists businesses_owner_idx
  on public.businesses (owner_id, updated_at);

create index if not exists business_members_user_idx
  on public.business_members (user_id);

-- ------------------------------------------------------- ownership helpers ----
--
-- SECURITY DEFINER so the membership check inside a policy does not recurse back
-- into business_members' own RLS policies.

create or replace function public.is_business_member(p_business uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.business_members m
    where m.business_id = p_business
      and m.user_id = auth.uid()
  );
$$;

create or replace function public.is_business_owner(p_business uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.businesses b
    where b.id = p_business
      and b.owner_id = auth.uid()
  );
$$;

-- A client may not hand in someone else's owner id, and a row can never be
-- reassigned to a different owner after it exists.
create or replace function public.enforce_row_owner()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if tg_table_name = 'profiles' then
    if tg_op = 'INSERT' then
      new.id := auth.uid();
    else
      new.id := old.id;
    end if;
  elsif tg_table_name = 'businesses' then
    if tg_op = 'INSERT' then
      new.owner_id := auth.uid();
    else
      new.owner_id := old.owner_id;
    end if;
  else
    if tg_op = 'INSERT' then
      new.user_id := auth.uid();
    else
      new.user_id := old.user_id;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_enforce_owner on public.profiles;
create trigger profiles_enforce_owner
  before insert or update on public.profiles
  for each row execute function public.enforce_row_owner();

drop trigger if exists businesses_enforce_owner on public.businesses;
create trigger businesses_enforce_owner
  before insert or update on public.businesses
  for each row execute function public.enforce_row_owner();

drop trigger if exists customers_enforce_owner on public.customers;
create trigger customers_enforce_owner
  before insert or update on public.customers
  for each row execute function public.enforce_row_owner();

drop trigger if exists transactions_enforce_owner on public.transactions;
create trigger transactions_enforce_owner
  before insert or update on public.transactions
  for each row execute function public.enforce_row_owner();

-- ------------------------------------------------------------------- RLS ----

alter table public.profiles         enable row level security;
alter table public.businesses       enable row level security;
alter table public.business_members enable row level security;
alter table public.customers        enable row level security;
alter table public.transactions     enable row level security;

-- profiles: a user may only ever touch their own row.
drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles
  for select to authenticated using (id = auth.uid());

drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own on public.profiles
  for insert to authenticated with check (id = auth.uid());

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists profiles_delete_own on public.profiles;
create policy profiles_delete_own on public.profiles
  for delete to authenticated using (id = auth.uid());

-- businesses: the owner always, members for read access.
drop policy if exists businesses_select on public.businesses;
create policy businesses_select on public.businesses
  for select to authenticated
  using (owner_id = auth.uid() or public.is_business_member(id));

drop policy if exists businesses_insert on public.businesses;
create policy businesses_insert on public.businesses
  for insert to authenticated with check (owner_id = auth.uid());

drop policy if exists businesses_update on public.businesses;
create policy businesses_update on public.businesses
  for update to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

drop policy if exists businesses_delete on public.businesses;
create policy businesses_delete on public.businesses
  for delete to authenticated using (owner_id = auth.uid());

-- business_members: visible to the member and the owner; managed by the owner.
drop policy if exists business_members_select on public.business_members;
create policy business_members_select on public.business_members
  for select to authenticated
  using (user_id = auth.uid() or public.is_business_owner(business_id));

drop policy if exists business_members_insert on public.business_members;
create policy business_members_insert on public.business_members
  for insert to authenticated
  with check (public.is_business_owner(business_id) or user_id = auth.uid());

drop policy if exists business_members_update on public.business_members;
create policy business_members_update on public.business_members
  for update to authenticated
  using (public.is_business_owner(business_id))
  with check (public.is_business_owner(business_id));

drop policy if exists business_members_delete on public.business_members;
create policy business_members_delete on public.business_members
  for delete to authenticated using (public.is_business_owner(business_id));

-- customers: private to the owner, readable by business members.
drop policy if exists customers_select on public.customers;
create policy customers_select on public.customers
  for select to authenticated
  using (
    user_id = auth.uid()
    or (business_id is not null and public.is_business_member(business_id))
  );

drop policy if exists customers_insert on public.customers;
create policy customers_insert on public.customers
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and (business_id is null or public.is_business_member(business_id))
  );

drop policy if exists customers_update on public.customers;
create policy customers_update on public.customers
  for update to authenticated
  using (user_id = auth.uid() or public.is_business_member(business_id))
  with check (user_id = auth.uid());

drop policy if exists customers_delete on public.customers;
create policy customers_delete on public.customers
  for delete to authenticated using (user_id = auth.uid());

-- transactions: same ownership shape as their parent customer.
drop policy if exists transactions_select on public.transactions;
create policy transactions_select on public.transactions
  for select to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1 from public.customers c
      where c.id = transactions.customer_id
        and c.business_id is not null
        and public.is_business_member(c.business_id)
    )
  );

drop policy if exists transactions_insert on public.transactions;
create policy transactions_insert on public.transactions
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.customers c
      where c.id = transactions.customer_id
        and (
          c.user_id = auth.uid()
          or (c.business_id is not null and public.is_business_member(c.business_id))
        )
    )
  );

drop policy if exists transactions_update on public.transactions;
create policy transactions_update on public.transactions
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists transactions_delete on public.transactions;
create policy transactions_delete on public.transactions
  for delete to authenticated using (user_id = auth.uid());

-- --------------------------------------------------------------- grants ----
--
-- RLS decides which rows, grants decide which verbs. `anon` gets nothing: no
-- CreditFlow table is reachable without a signed-in user.

revoke all on public.profiles         from anon;
revoke all on public.businesses       from anon;
revoke all on public.business_members from anon;
revoke all on public.customers        from anon;
revoke all on public.transactions     from anon;

grant select, insert, update, delete on public.profiles         to authenticated;
grant select, insert, update, delete on public.businesses       to authenticated;
grant select, insert, update, delete on public.business_members to authenticated;
grant select, insert, update, delete on public.customers        to authenticated;
grant select, insert, update, delete on public.transactions     to authenticated;

grant execute on function public.is_business_member(uuid) to authenticated;
grant execute on function public.is_business_owner(uuid) to authenticated;
