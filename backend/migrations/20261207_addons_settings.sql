-- CineBox addon and mobile settings sync; every row belongs to one authenticated user/profile.
create table public.addons (
    user_id uuid not null references auth.users(id) on delete cascade,
    profile_id integer not null,
    url text not null check (length(url) between 1 and 4096),
    name text not null default '' check (length(name) <= 512),
    enabled boolean not null default true,
    sort_order integer not null default 0,
    primary key (user_id, profile_id, url),
    foreign key (user_id, profile_id) references public.cinebox_profiles(user_id, profile_index) on delete cascade
);
alter table public.addons enable row level security;
revoke all on public.addons from public, anon, authenticated;
grant select on public.addons to authenticated;
create policy "Users manage their own addons" on public.addons for all to authenticated
    using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create table public.cinebox_profile_settings (
    user_id uuid not null references auth.users(id) on delete cascade,
    profile_id integer not null,
    platform text not null check (length(platform) between 1 and 32),
    settings_json jsonb not null check (jsonb_typeof(settings_json) = 'object' and pg_column_size(settings_json) <= 1048576),
    updated_at timestamptz not null default now(),
    primary key (user_id, profile_id, platform),
    foreign key (user_id, profile_id) references public.cinebox_profiles(user_id, profile_index) on delete cascade
);
alter table public.cinebox_profile_settings enable row level security;
revoke all on public.cinebox_profile_settings from public, anon, authenticated;
grant select on public.cinebox_profile_settings to authenticated;
create policy "Users manage their own settings" on public.cinebox_profile_settings for all to authenticated
    using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create function public.sync_push_addons(p_profile_id integer, p_addons jsonb, p_origin_client_id text default null)
returns void language plpgsql security definer set search_path = pg_catalog, public as $$
begin
    if auth.uid() is null then raise exception 'Authentication required'; end if;
    if p_addons is null or jsonb_typeof(p_addons) <> 'array' or jsonb_array_length(p_addons) > 500 then
        raise exception 'Invalid addon payload';
    end if;
    -- Serialize whole-list updates per profile. The foreign key alone does not prevent
    -- two concurrent replacements from interleaving.
    perform 1 from public.cinebox_profiles where user_id = auth.uid() and profile_index = p_profile_id for update;
    if not found then raise exception 'Profile not found'; end if;
    delete from public.addons where user_id = auth.uid() and profile_id = p_profile_id;
    insert into public.addons(user_id, profile_id, url, name, enabled, sort_order)
    select auth.uid(), p_profile_id, url, coalesce(name, ''), coalesce(enabled, true), coalesce(sort_order, 0)
    from jsonb_to_recordset(p_addons) as a(url text, name text, enabled boolean, sort_order integer);
end;
$$;

create function public.sync_pull_profile_settings_blob(p_profile_id integer, p_platform text)
returns table(profile_id integer, settings_json jsonb, updated_at timestamptz)
language sql stable security invoker set search_path = pg_catalog, public as $$
    select s.profile_id, s.settings_json, s.updated_at from public.cinebox_profile_settings s
    where s.user_id = (select auth.uid()) and s.profile_id = p_profile_id and s.platform = p_platform;
$$;

create function public.sync_push_profile_settings_blob(
    p_profile_id integer, p_platform text, p_settings_json jsonb, p_origin_client_id text default null
) returns void language plpgsql security definer set search_path = pg_catalog, public as $$
begin
    if auth.uid() is null then raise exception 'Authentication required'; end if;
    if p_settings_json is null or jsonb_typeof(p_settings_json) <> 'object' or pg_column_size(p_settings_json) > 1048576 then
        raise exception 'Invalid settings payload';
    end if;
    insert into public.cinebox_profile_settings(user_id, profile_id, platform, settings_json)
    values(auth.uid(), p_profile_id, p_platform, p_settings_json)
    on conflict (user_id, profile_id, platform) do update
        set settings_json = excluded.settings_json, updated_at = now();
end;
$$;

revoke all on function public.sync_push_addons(integer, jsonb, text) from public, anon;
revoke all on function public.sync_pull_profile_settings_blob(integer, text) from public, anon;
revoke all on function public.sync_push_profile_settings_blob(integer, text, jsonb, text) from public, anon;
grant execute on function public.sync_push_addons(integer, jsonb, text) to authenticated;
grant execute on function public.sync_pull_profile_settings_blob(integer, text) to authenticated;
grant execute on function public.sync_push_profile_settings_blob(integer, text, jsonb, text) to authenticated;
