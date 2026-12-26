alter table public.voters
  add column has_voter_id boolean not null default true,
  add column mobile text check (mobile ~ '^[0-9]{10}$'),
  add column aadhaar text,
  alter column bhaag_no drop not null,
  alter column voter_no drop not null,
  add constraint valid_identity check (
    (has_voter_id and bhaag_no is not null and voter_no is not null and aadhaar is null)
    or (not has_voter_id and bhaag_no is null and voter_no is null and aadhaar is not null and aadhaar ~ '^[2-9][0-9]{11}$')
  );
create unique index voters_unique_aadhaar on public.voters(aadhaar) where aadhaar is not null;
-- Existing rows may lack a phone until their next edit.
alter table public.voters add constraint mobile_required check (mobile is not null) not valid;
grant insert(id,has_voter_id,mobile,aadhaar),update(has_voter_id,mobile,aadhaar) on public.voters to authenticated;
