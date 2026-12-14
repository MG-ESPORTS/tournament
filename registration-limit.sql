begin;
-- Serialize registration changes per tournament, including simultaneous signups.
create or replace function public.mg_enforce_th_capacity() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
 if new.town_hall is null or new.town_hall not in (17,18,19) then
  raise exception 'Only TH17, TH18 and TH19 are eligible';
 end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.tournament_id::text, 0));
 if (select count(*) from public.registrations r where r.tournament_id=new.tournament_id and r.town_hall=new.town_hall and r.id is distinct from new.id) >= 32 then
  raise exception 'TH% registration is full (32/32)', new.town_hall;
 end if;
 return new;
end; $$;
revoke all on function public.mg_enforce_th_capacity() from public;
drop trigger if exists mg_th_capacity on public.registrations;
create trigger mg_th_capacity before insert or update of tournament_id,town_hall on public.registrations for each row execute function public.mg_enforce_th_capacity();
create or replace function public.mg_th_counts(p_tournament_id uuid)
returns table(town_hall integer, registered bigint)
language sql stable security definer set search_path = '' as $$
 select h.th, count(r.id) from (values (17),(18),(19)) h(th)
 left join public.registrations r on r.town_hall=h.th and r.tournament_id=p_tournament_id group by h.th order by h.th;
$$;
revoke all on function public.mg_th_counts(uuid) from public;
grant execute on function public.mg_th_counts(uuid) to anon, authenticated;
-- Existing global limit must allow all three groups.
update public.tournaments set max_players=96 where id=(select id from public.tournaments order by created_at desc limit 1);
commit;
