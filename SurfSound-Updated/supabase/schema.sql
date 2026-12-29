-- Run in the Surf Sound Supabase project's SQL Editor.
-- Creates one private bookmark table. Safe to rerun.
create table if not exists public.surf_saved_beaches (
    user_id uuid not null references auth.users(id) on delete cascade,
    beach_id text not null,
    name text not null,
    region text not null,
    latitude double precision not null check (latitude between -90 and 90),
    longitude double precision not null check (longitude between -180 and 180),
    orientation double precision check (orientation between 0 and 360),
    created_at timestamptz not null default now(),
    primary key (user_id, beach_id)
);

alter table public.surf_saved_beaches enable row level security;
revoke all on public.surf_saved_beaches from anon;
grant select, insert, update, delete on public.surf_saved_beaches to authenticated;

drop policy if exists "Users read their own beaches" on public.surf_saved_beaches;
create policy "Users read their own beaches" on public.surf_saved_beaches
    for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "Users insert their own beaches" on public.surf_saved_beaches;
create policy "Users insert their own beaches" on public.surf_saved_beaches
    for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists "Users update their own beaches" on public.surf_saved_beaches;
create policy "Users update their own beaches" on public.surf_saved_beaches
    for update to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

drop policy if exists "Users delete their own beaches" on public.surf_saved_beaches;
create policy "Users delete their own beaches" on public.surf_saved_beaches
    for delete to authenticated using ((select auth.uid()) = user_id);
