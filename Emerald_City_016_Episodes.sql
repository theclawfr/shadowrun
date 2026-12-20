-- Emerald City 0.16.0 • SQL Editor du projet de la carte, une seule exécution.
-- Extension additive. Aucune mise à jour des lieux ni des notes existantes.
-- Seuls les codes SnnEnn du champ privé "episode" sont repris. Ils démarrent masqués.
begin;
set local lock_timeout='6s';
do $$
begin
  if not exists (select 1 from public.districts where code='downtown' and description like '%"supabase-v15"%')
     or not exists(select 1 from emerald_private.gm_users)
     or (select count(*) from pg_class where oid in ('public.poi_private'::regclass,'public.pois'::regclass) and relrowsecurity)<>2
  then raise exception 'Vérifier le projet Emerald City, la migration 0.15 et les droits'; end if;
end $$;

create table public.ec_episodes (
 code text primary key check(code ~ '^S[0-9]{2,3}E[0-9]{2,3}$'),
 title text not null default '' check(length(title)<=120),
 published boolean not null default false
);
create table public.ec_episode_pois (
 episode_code text references public.ec_episodes(code) on delete cascade on update cascade,
 poi_id uuid references public.pois(id) on delete cascade,
 primary key(episode_code,poi_id)
);
create index ec_episode_pois_poi on public.ec_episode_pois(poi_id);
alter table public.ec_episodes enable row level security;
alter table public.ec_episode_pois enable row level security;
revoke all on public.ec_episodes,public.ec_episode_pois from public,anon,authenticated;
grant select on public.ec_episodes,public.ec_episode_pois to anon,authenticated;
grant insert,update,delete on public.ec_episodes,public.ec_episode_pois to authenticated;
create policy episodes_read on public.ec_episodes for select to anon,authenticated using(published);
create policy episodes_manage on public.ec_episodes for all to authenticated
 using((select emerald_private.is_gm())) with check((select emerald_private.is_gm()));
create policy links_read on public.ec_episode_pois for select to anon,authenticated using(
 exists(select 1 from public.ec_episodes e where e.code=episode_code and e.published)
 and exists(select 1 from public.pois p where p.id=poi_id and p.status='published'));
create policy links_manage on public.ec_episode_pois for all to authenticated
 using((select emerald_private.is_gm())) with check((select emerald_private.is_gm()));

create temporary table ec_legacy_codes on commit drop as
 select distinct n.poi_id, (m.parts)[1] as code from public.poi_private n
 cross join lateral regexp_matches(upper(n.episode),'(S[0-9]{2,3}E[0-9]{2,3})','g') as m(parts);
insert into public.ec_episodes(code) select distinct code from ec_legacy_codes;
insert into public.ec_episode_pois(episode_code,poi_id) select code,poi_id from ec_legacy_codes;

-- Même instantané pour les épisodes et leurs lieux. Les politiques restent appliquées.
create function public.ec_episode_catalog() returns jsonb language sql stable security invoker
set search_path='' as $catalog$
 select coalesce(jsonb_agg(jsonb_build_object('code',e.code,'title',e.title,'published',e.published,
 'pois',coalesce((select jsonb_agg(l.poi_id order by l.poi_id) from public.ec_episode_pois l where l.episode_code=e.code),'[]'::jsonb))
 order by e.code),'[]'::jsonb) from public.ec_episodes e
$catalog$;
revoke all on function public.ec_episode_catalog() from public,anon,authenticated;
grant execute on function public.ec_episode_catalog() to anon,authenticated;

-- Mise à jour atomique de la fiche, des notes et de toutes les associations.
create function public.ec_save_poi(p_id uuid,p_data jsonb,p_private jsonb,p_codes text[])
returns uuid language plpgsql security invoker set search_path='' as $save$
declare v_id uuid; v public.pois;
begin
 if public.is_gm() is distinct from true or p_codes is null then raise exception 'Accès refusé ou liste absente'; end if;
 v:=jsonb_populate_record(null::public.pois,p_data);
 if p_id is null then
  insert into public.pois(name,category_code,district_code,neighborhood_code,latitude,longitude,address,description,discord_url,status)
  values(v.name,v.category_code,v.district_code,v.neighborhood_code,v.latitude,v.longitude,v.address,v.description,v.discord_url,v.status)
  returning id into v_id;
 else
  update public.pois set name=v.name,category_code=v.category_code,district_code=v.district_code,
   neighborhood_code=v.neighborhood_code,latitude=v.latitude,longitude=v.longitude,address=v.address,
   description=v.description,discord_url=v.discord_url,status=v.status where id=p_id returning id into strict v_id;
 end if;
 insert into public.poi_private(poi_id,episode,notes,discord_url)
 values(v_id,coalesce(p_private->>'episode',''),coalesce(p_private->>'notes',''),nullif(p_private->>'discord_url',''))
 on conflict(poi_id) do update set episode=excluded.episode,notes=excluded.notes,discord_url=excluded.discord_url;
 delete from public.ec_episode_pois where poi_id=v_id;
 insert into public.ec_episode_pois(episode_code,poi_id) select distinct unnest(p_codes),v_id;
 return v_id;
end $save$;
revoke all on function public.ec_save_poi(uuid,jsonb,jsonb,text[]) from public,anon,authenticated;
grant execute on function public.ec_save_poi(uuid,jsonb,jsonb,text[]) to authenticated;

set local role anon;
do $$
begin
 if public.ec_episode_catalog()<>'[]'::jsonb or exists(select from public.ec_episode_pois)
 or has_function_privilege(current_user,'public.ec_save_poi(uuid,jsonb,jsonb,text[])','execute')
 then raise exception 'Échec du contrôle visiteur'; end if;
end $$;
reset role;
set local role authenticated;
set local "request.jwt.claim.sub"='00000000-0000-4000-8000-000000000099';
set local "request.jwt.claims"='{"role":"authenticated","sub":"00000000-0000-4000-8000-000000000099"}';
do $$
begin
 if public.is_gm() is distinct from false or public.ec_episode_catalog()<>'[]'::jsonb or exists(select from public.ec_episode_pois)
 then raise exception 'Échec du contrôle joueur'; end if;
end $$;
reset role;
notify pgrst,'reload schema';
commit;
select 'Extension 0.16 installée' as resultat, (select count(*) from public.ec_episodes) as episodes_prives,
 (select count(*) from public.ec_episode_pois) as associations,(select count(*) from public.pois) as lieux;
