begin;
create table if not exists public.public_knockout_brackets (
 tournament_id uuid not null references public.tournaments(id) on delete cascade,
 town_hall integer not null check (town_hall in (17,18,19)),
 round_number integer not null check (round_number between 1 and 4),
 match_number integer not null check (match_number between 1 and 8 and match_number <= power(2,4-round_number)),
 player1_name text not null, player2_name text not null,
 winner_slot integer check (winner_slot in (1,2)),
 primary key(tournament_id,town_hall,round_number,match_number)
);
alter table public.public_knockout_brackets enable row level security;
grant select on public.public_knockout_brackets to anon, authenticated;
drop policy if exists "Public knockout read" on public.public_knockout_brackets;
create policy "Public knockout read" on public.public_knockout_brackets for select to anon,authenticated using (true);
create table if not exists public.mg_bracket_state (
 tournament_id uuid not null references public.tournaments(id) on delete cascade,
 town_hall integer not null check(town_hall in (17,18,19)),
 state jsonb not null, revision integer not null default 1,
 primary key(tournament_id,town_hall)
);
alter table public.mg_bracket_state enable row level security;
revoke all on public.mg_bracket_state from anon, authenticated;
grant select on public.mg_bracket_state to authenticated;
drop policy if exists mg_bracket_admin_read on public.mg_bracket_state;
create policy mg_bracket_admin_read on public.mg_bracket_state for select to authenticated using(public.is_admin());
create or replace function public.mg_save_bracket(p_tournament uuid,p_th integer,p_revision integer,p_state jsonb,p_public jsonb) returns integer
language plpgsql security definer set search_path='' as $$
declare v integer;
begin
 if not coalesce(public.is_admin(),false) then raise exception 'Administrator required'; end if;
 if p_th not in (17,18,19) then raise exception 'Invalid Town Hall'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_tournament::text||':'||p_th::text,0));
 select revision into v from public.mg_bracket_state where tournament_id=p_tournament and town_hall=p_th;
 if coalesce(v,0)<>p_revision then raise exception 'Bracket changed in another session. Refresh first.'; end if;
 v:=coalesce(v,0)+1;
 insert into public.mg_bracket_state values(p_tournament,p_th,p_state,v) on conflict(tournament_id,town_hall) do update set state=excluded.state,revision=excluded.revision;
 delete from public.public_knockout_brackets where tournament_id=p_tournament and town_hall=p_th;
 insert into public.public_knockout_brackets(tournament_id,town_hall,round_number,match_number,player1_name,player2_name,winner_slot)
 select p_tournament,p_th,x.round_number,x.match_number,x.player1_name,x.player2_name,x.winner_slot from pg_catalog.jsonb_to_recordset(p_public) as x(round_number integer,match_number integer,player1_name text,player2_name text,winner_slot integer);
 return v;
end; $$;
revoke all on function public.mg_save_bracket(uuid,integer,integer,jsonb,jsonb) from public;
grant execute on function public.mg_save_bracket(uuid,integer,integer,jsonb,jsonb) to authenticated;
commit;
NOTIFY pgrst, 'reload schema';

