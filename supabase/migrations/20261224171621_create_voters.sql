create table public.voters (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  father_name text not null check (char_length(btrim(father_name)) between 1 and 120),
  house_no text not null check (char_length(btrim(house_no)) between 1 and 40),
  gali_no text not null check (char_length(btrim(gali_no)) between 1 and 40),
  colony_name text not null check (char_length(btrim(colony_name)) between 1 and 120),
  bhaag_no text not null check (char_length(btrim(bhaag_no)) between 1 and 40),
  voter_no text not null check (char_length(btrim(voter_no)) between 1 and 40)
);

-- Voter serial numbers can repeat across different parts of an electoral roll.
create unique index voters_one_per_part on public.voters
  (owner_id, lower(btrim(bhaag_no)), lower(btrim(voter_no)));
create index voters_owner_page on public.voters (owner_id, id);

alter table public.voters enable row level security;
revoke all on public.voters from public, anon, authenticated;
grant select, delete on public.voters to authenticated;
grant insert (name, father_name, house_no, gali_no, colony_name, bhaag_no, voter_no),
      update (name, father_name, house_no, gali_no, colony_name, bhaag_no, voter_no)
  on public.voters to authenticated;

create policy "Manage own voter register" on public.voters
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));
