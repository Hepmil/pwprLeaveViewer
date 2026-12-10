
begin;
update public.settings set minimum=greatest(coalesce(minimum,3),3);
alter table public.settings add constraint minimum_three check(minimum is not null and minimum>=3);
create table public.leave_entitlements(
 staff_id uuid references public.staff(id), leave_year integer check(leave_year between 2000 and 2200),
 annual numeric(7,2) not null default 0 check(annual>=0), carry numeric(7,2) not null default 0 check(carry>=0),
 verified_total numeric(7,2) check(verified_total>=0), primary key(staff_id,leave_year));
alter table public.leave_entitlements enable row level security;
revoke all on public.leave_entitlements from public,anon,authenticated;
grant select on public.leave_entitlements to authenticated;
create policy entitlement_read on public.leave_entitlements for select to authenticated using(public.is_active() and (staff_id=auth.uid() or public.is_sm()));
create function public.declare_leave(y integer,a numeric,c numeric) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_active() then raise exception 'Access denied'; end if;
 perform pg_catalog.pg_advisory_xact_lock(310031);
 insert into public.leave_entitlements(staff_id,leave_year,annual,carry) values(auth.uid(),y,a,c)
 on conflict(staff_id,leave_year) do update set annual=excluded.annual,carry=excluded.carry;
end $$;
create function public.verify_leave(sid uuid,y integer,total numeric) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_sm() then raise exception 'Access denied'; end if;
 perform pg_catalog.pg_advisory_xact_lock(310031);
 update public.leave_entitlements set verified_total=total where staff_id=sid and leave_year=y;
 if not found then raise exception 'Declaration missing'; end if;
end $$;
-- All ordinary availability mutations must use the checked RPC.
revoke insert,update,delete on public.availability from authenticated;
revoke insert,update,delete on public.private_reasons from authenticated;
alter table public.availability add column reserved_at timestamptz;
create or replace function public.save_availability(rows jsonb) returns void language plpgsql security definer set search_path='' as $$
declare r jsonb; sid uuid; d date; s text; st text; why text; oldst text; balance numeric; used numeric; minimum_staff integer; n integer;
begin
 if not public.is_active() then raise exception 'Access denied'; end if;
 if jsonb_typeof(rows)<>'array' or jsonb_array_length(rows) not between 1 and 734 then raise exception 'Invalid range'; end if;
 perform pg_catalog.pg_advisory_xact_lock(310031);
 select minimum into minimum_staff from public.settings where id=1;
 for r in select value from jsonb_array_elements(rows) loop
 sid=(r->>'staff_id')::uuid; d=(r->>'day')::date; s=r->>'slot'; st=r->>'status'; why=coalesce(r->>'reason','');
 if sid<>auth.uid() and not public.is_sm() then raise exception 'Access denied'; end if;
 if not exists(select 1 from public.staff where id=sid and active) then raise exception 'Inactive employee'; end if;
 if d<(now() at time zone 'Asia/Singapore')::date then raise exception 'Past dates cannot be changed'; end if;
 if st='Custom reason' and length(trim(why))=0 then raise exception 'Reason required'; end if;
 select status into oldst from public.availability where staff_id=sid and day=d and slot=s;
 if st='Leave' and oldst is distinct from 'Leave' then
 if oldst is distinct from 'On duty' then raise exception 'Leave requires confirmed on-duty schedule'; end if;
 select verified_total into balance from public.leave_entitlements where staff_id=sid and leave_year=extract(year from d);
 select count(*)*0.5 into used from public.availability where staff_id=sid and status='Leave' and extract(year from day)=extract(year from d);
 if balance is null or used+0.5>balance then raise exception 'Insufficient verified leave'; end if;
 select count(*) into n from public.availability a join public.staff t on t.id=a.staff_id where t.active and a.day=d and a.slot=s and a.status='On duty' and a.staff_id<>sid;
 if n<minimum_staff then raise exception 'Minimum manpower would be breached on % %',d,s; end if;
 end if;
 if r ? 'expected_status' and oldst is distinct from (r->>'expected_status') then raise exception 'Booking changed; refresh and retry'; end if;
 if oldst='Leave' and st<>'Leave' and (st<>'On duty' or coalesce(r->>'expected_status','')<>'Leave') then raise exception 'Use the cancellation or rescheduling action'; end if;
 insert into public.availability(staff_id,day,slot,status,reason,reserved_at) values(sid,d,s,st,'',case when st='Leave' then clock_timestamp() end)
 on conflict(staff_id,day,slot) do update set status=excluded.status,reason='',reserved_at=case when excluded.status='Leave' then coalesce(public.availability.reserved_at,excluded.reserved_at) end;
 if st='Custom reason' then insert into public.private_reasons values(sid,d,s,why) on conflict(staff_id,day,slot) do update set reason=excluded.reason; else delete from public.private_reasons where staff_id=sid and day=d and slot=s; end if;
 end loop;
end $$;
revoke all on function public.declare_leave(integer,numeric,numeric),public.verify_leave(uuid,integer,numeric),public.save_availability(jsonb) from public,anon;
grant execute on function public.declare_leave(integer,numeric,numeric),public.verify_leave(uuid,integer,numeric),public.save_availability(jsonb) to authenticated;
create function public.schedule_lock() returns trigger language plpgsql set search_path='' as $$ begin perform pg_catalog.pg_advisory_xact_lock(310031); return null; end $$;
create trigger staff_schedule_lock before insert or update or delete on public.staff for each statement execute function public.schedule_lock();
create trigger settings_schedule_lock before insert or update or delete on public.settings for each statement execute function public.schedule_lock();
create trigger audit_entitlement after insert or update on public.leave_entitlements for each row execute function public.audit_change();
commit;
