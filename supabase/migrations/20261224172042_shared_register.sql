-- One neighbourhood register. Only a project administrator manages membership.
create table public.register_members (
  email text primary key check (email = lower(btrim(email)) and length(email) > 0)
);
alter table public.register_members enable row level security;
revoke all on public.register_members from public, anon, authenticated;
grant select on public.register_members to authenticated;
create policy "Check own membership" on public.register_members for select
  to authenticated using (email = lower((select auth.jwt()) ->> 'email'));

drop policy "Manage own voter register" on public.voters;
drop index public.voters_one_per_part;
drop index public.voters_owner_page;
-- A person's removal from the team must not delete the neighbourhood roll.
alter table public.voters drop constraint voters_owner_id_fkey,
  alter column owner_id drop not null,
  add constraint voters_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete set null,
  add column created_at timestamptz not null default now();
create unique index voters_one_per_part on public.voters
  (lower(btrim(bhaag_no)), lower(btrim(voter_no)));
create index voters_owner on public.voters(owner_id);
create index voters_newest on public.voters(created_at desc,id desc);

create policy "Members read shared register" on public.voters for select to authenticated
  using ((select auth.uid()) is not null and
    lower((select auth.jwt()) ->> 'email') in (select email from public.register_members));
create policy "Members add own entries" on public.voters for insert to authenticated
  with check (owner_id = (select auth.uid()) and
    lower((select auth.jwt()) ->> 'email') in (select email from public.register_members));
create policy "Members correct shared entries" on public.voters for update to authenticated
  using ((select auth.uid()) is not null and
    lower((select auth.jwt()) ->> 'email') in (select email from public.register_members))
  with check ((select auth.uid()) is not null and
    lower((select auth.jwt()) ->> 'email') in (select email from public.register_members));
create policy "Members remove shared entries" on public.voters for delete to authenticated
  using ((select auth.uid()) is not null and
    lower((select auth.jwt()) ->> 'email') in (select email from public.register_members));
