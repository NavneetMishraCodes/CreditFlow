-- CreditFlow — membership hardening
--
-- Audit finding: `business_members_insert` allowed any signed-in user to insert
-- a row for *themselves* into any business:
--
--   with check (public.is_business_owner(business_id) or user_id = auth.uid())
--
-- Because `public.is_business_member()` trusts that table, a user who knew (or
-- guessed) a business id could join it as `role = 'owner'` and then read that
-- business's parties and entries through `customers_select` / `transactions_select`.
-- The app never writes `business_members` from the client, so the self-join has
-- no legitimate use and is removed: only the business owner may add a member.
--
-- Apply with the Supabase SQL editor, or `supabase db push`.
-- Idempotent: re-running replaces the policy.

drop policy if exists business_members_insert on public.business_members;
create policy business_members_insert on public.business_members
  for insert to authenticated
  with check (public.is_business_owner(business_id));

-- A member's own row must not be editable into another role either; the update
-- policy already requires the owner, and this keeps that explicit.
drop policy if exists business_members_update on public.business_members;
create policy business_members_update on public.business_members
  for update to authenticated
  using (public.is_business_owner(business_id))
  with check (public.is_business_owner(business_id));

-- `customers_update` advertised a membership bypass in USING but nothing in the
-- code path needs it (WITH CHECK already restricts writes to the row owner), so
-- state the real rule instead of a policy that half-allows something.
drop policy if exists customers_update on public.customers;
create policy customers_update on public.customers
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
