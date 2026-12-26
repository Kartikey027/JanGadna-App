begin;
insert into public.register_members (email) values ('first@example.invalid'),('second@example.invalid');
insert into auth.users (id) values ('bb9f21f2-ffbe-48a7-91c7-19fcc219f00a'), ('bb9f21f2-ffbe-48a7-91c7-19fcc219f00b');
set local role authenticated;
set local request.jwt.claims = '{"sub":"bb9f21f2-ffbe-48a7-91c7-19fcc219f00a","email":"first@example.invalid"}';
insert into public.voters (name,father_name,house_no,gali_no,colony_name,bhaag_no,voter_no,mobile) values ('Test','Father','2','3','Sample','1','TEST001','9000000000');
insert into public.voters(id,name,father_name,house_no,gali_no,colony_name,has_voter_id,mobile,aadhaar) values(gen_random_uuid(),'Example','Relative','2','3','Sample',false,'9000000000','222222222222');
set local request.jwt.claims = '{"sub":"bb9f21f2-ffbe-48a7-91c7-19fcc219f00b","email":"second@example.invalid"}';
do $$begin
  update public.voters set name='Changed' where voter_no='TEST001';
  if not found then raise exception 'second member cannot edit'; end if;
  begin
    insert into public.voters (name,father_name,house_no,gali_no,colony_name,bhaag_no,voter_no,mobile) values ('Test','Father','2','3','Sample','1','test001','9000000000');
    raise exception 'duplicate allowed';
  exception when unique_violation then null; end;
end$$;
set local request.jwt.claims = '{"sub":"bb9f21f2-ffbe-48a7-91c7-19fcc219f00b","email":"stranger@example.invalid"}';
do $$begin
  if exists(select from public.voters) then raise exception 'outsider can read'; end if;
  delete from public.voters where voter_no='TEST001';
  if found then raise exception 'outsider can delete'; end if;
  begin
    insert into public.voters (name,father_name,house_no,gali_no,colony_name,bhaag_no,voter_no,mobile) values ('Test','Father','2','3','Sample','1','TEST002','9000000000');
    raise exception 'outsider can insert';
  exception when insufficient_privilege then null; end;
end$$;
set local request.jwt.claims = '{"sub":"bb9f21f2-ffbe-48a7-91c7-19fcc219f00a","email":"first@example.invalid"}';
select name,created_at is not null as dated,has_table_privilege('anon','public.voters','select') as anon_read from public.voters where voter_no='TEST001';
rollback;
