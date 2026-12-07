-- Minimal CineBox account profile storage. All rows are owned by auth.uid().
-- The other Nuvio sync RPCs and PIN, party, and device-link features are not included.
create table public.cinebox_profiles (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    profile_index integer not null check (profile_index between 1 and 6),
    name text not null check (length(name) between 1 and 80),
    avatar_color_hex text not null default '#1E88E5',
    avatar_id text,
    avatar_url text,
    profile_background_id text,
    profile_background_url text,
    uses_primary_addons boolean not null default false,
    uses_primary_plugins boolean not null default false,
    pin_enabled boolean not null default false,
    pin_locked_until timestamptz,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (user_id, profile_index)
);

alter table public.cinebox_profiles enable row level security;
revoke all on public.cinebox_profiles from public, anon, authenticated;
grant select, insert, update, delete on public.cinebox_profiles to authenticated;
create policy "Users manage their own profiles" on public.cinebox_profiles
    for all to authenticated
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

create function public.sync_pull_profiles()
returns setof public.cinebox_profiles
language sql stable security invoker
set search_path = pg_catalog, public
as $$
    select * from public.cinebox_profiles
    where user_id = (select auth.uid())
    order by profile_index;
$$;

create function public.sync_push_profiles(
    p_client_max_profiles integer,
    p_profiles jsonb,
    p_origin_client_id text default null
) returns void
language plpgsql security invoker
set search_path = pg_catalog, public
as $$
begin
    if auth.uid() is null then raise exception 'Authentication required'; end if;
    if p_client_max_profiles is null or p_client_max_profiles < 1 or p_client_max_profiles > 6
        or p_profiles is null or jsonb_typeof(p_profiles) <> 'array'
        or jsonb_array_length(p_profiles) > p_client_max_profiles then
        raise exception 'Invalid profile payload';
    end if;
    insert into public.cinebox_profiles (
        user_id, profile_index, name, avatar_color_hex, avatar_id, avatar_url,
        profile_background_id, profile_background_url, uses_primary_addons, uses_primary_plugins
    )
    select auth.uid(), profile_index, name, coalesce(avatar_color_hex, '#1E88E5'), avatar_id, avatar_url,
        profile_background_id, profile_background_url, coalesce(uses_primary_addons, false),
        coalesce(uses_primary_plugins, false)
    from jsonb_to_recordset(p_profiles) as p(
        profile_index integer, name text, avatar_color_hex text, avatar_id text, avatar_url text,
        profile_background_id text, profile_background_url text, uses_primary_addons boolean,
        uses_primary_plugins boolean
    )
    on conflict (user_id, profile_index) do update set
        name = excluded.name, avatar_color_hex = excluded.avatar_color_hex,
        avatar_id = excluded.avatar_id, avatar_url = excluded.avatar_url,
        profile_background_id = excluded.profile_background_id,
        profile_background_url = excluded.profile_background_url,
        uses_primary_addons = excluded.uses_primary_addons,
        uses_primary_plugins = excluded.uses_primary_plugins, updated_at = now();
end;
$$;

create function public.sync_delete_profile_data(p_profile_id integer, p_origin_client_id text default null)
returns void
language plpgsql security invoker
set search_path = pg_catalog, public
as $$
begin
    if auth.uid() is null then raise exception 'Authentication required'; end if;
    delete from public.cinebox_profiles where user_id = auth.uid() and profile_index = p_profile_id;
end;
$$;

revoke all on function public.sync_pull_profiles() from public, anon;
revoke all on function public.sync_push_profiles(integer, jsonb, text) from public, anon;
revoke all on function public.sync_delete_profile_data(integer, text) from public, anon;
grant execute on function public.sync_pull_profiles() to authenticated;
grant execute on function public.sync_push_profiles(integer, jsonb, text) to authenticated;
grant execute on function public.sync_delete_profile_data(integer, text) to authenticated;
