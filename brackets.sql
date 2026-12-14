-- Separate public knockout records; no registration contact information exposed.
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
grant insert,update,delete on public.public_knockout_brackets to authenticated;
create policy "Public knockout read" on public.public_knockout_brackets for select to anon,authenticated using (true);
create policy "Admin knockout manage" on public.public_knockout_brackets for all to authenticated using (public.is_admin()) with check (public.is_admin());
