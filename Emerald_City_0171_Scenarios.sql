-- Emerald City 0.17.1 | À exécuter une fois après Emerald_City_016_Episodes.sql
-- La carte reste compatible avec la version 0.16 avant cette installation.
-- Le script conserve les POI et les notes MJ. Les nouvelles associations sont privées par défaut.
begin;
set local lock_timeout='6s';
do $pre$
begin
 if to_regprocedure('public.ec_save_poi(uuid,jsonb,jsonb,text[])') is null
    or to_regprocedure('public.ec_episode_catalog()') is null
    or not exists(select 1 from emerald_private.gm_users)
    or (select count(*) from pg_class where oid in ('public.ec_episodes'::regclass,
        'public.ec_episode_pois'::regclass,'public.pois'::regclass) and relrowsecurity)<>3
 then raise exception 'Vérifier la base Emerald City et son extension 0.16.'; end if;
end $pre$;

lock table public.ec_episodes,public.ec_episode_pois in share row exclusive mode;
-- Conserver la visibilité des anciennes associations publiques. Leur historique exact
-- n'est pas déductible des cases globales "Visité" et "Connu".
do $setup$
begin
 if not exists (select 1 from information_schema.columns where table_schema='public'
   and table_name='ec_episode_pois' and column_name='discovery') then
   alter table public.ec_episode_pois add column discovery text not null default 'hidden'
     check(discovery in ('hidden','linked','known','visited'));
   update public.ec_episode_pois l set discovery='linked'
     from public.ec_episodes e,public.pois p
     where e.code=l.episode_code and e.published and p.id=l.poi_id and p.status='published';
 end if;
end $setup$;

-- Variante à trois chiffres créée par une ancienne référence MJ.
-- Si les deux existent, garder le titre et la visibilité de S01E04.
do $fix$
begin
 if exists(select from public.ec_episodes where code='S01E004') then
   if exists(select from public.ec_episodes where code='S01E04') then
     update public.ec_episodes e set title=old.title from public.ec_episodes old
      where old.code='S01E004' and e.code='S01E04' and e.title='' and (old.published or not e.published);
     insert into public.ec_episode_pois as dst(episode_code,poi_id,discovery)
       select 'S01E04',l.poi_id,case when e.published then l.discovery else 'hidden' end
       from public.ec_episode_pois l join public.ec_episodes e on e.code=l.episode_code
       where l.episode_code='S01E004'
       on conflict(episode_code,poi_id) do update set discovery=
         case when dst.discovery='hidden' then excluded.discovery else dst.discovery end;
     delete from public.ec_episodes where code='S01E004';
   else
     update public.ec_episodes set code='S01E04' where code='S01E004';
   end if;
 end if;
 if not exists(select from pg_constraint where conrelid='public.ec_episodes'::regclass and conname='ec_episode_canonical') then
   alter table public.ec_episodes add constraint ec_episode_canonical
     check(code ~ '^S([0-9]{2}|[1-9][0-9]{2})E([0-9]{2}|[1-9][0-9]{2})$') not valid;
 end if;
end $fix$;

-- L'accès MJ reste régi par links_manage. La règle s'applique aussi aux lectures directes.
alter policy links_read on public.ec_episode_pois using (
 discovery in ('known','visited','linked')
 and exists(select from public.ec_episodes e where e.code=episode_code and e.published)
 and exists(select from public.pois p where p.id=poi_id and p.status='published'));

create or replace function public.ec_episode_catalog() returns jsonb language sql stable security invoker
set search_path='' as $catalog$
 select coalesce(jsonb_agg(jsonb_build_object('code',e.code,'title',e.title,'published',e.published,
 'pois',coalesce(a.ids,'[]'::jsonb),'states',coalesce(a.states,'{}'::jsonb))
 order by e.code),'[]'::jsonb)
 from public.ec_episodes e
 cross join lateral (select jsonb_agg(l.poi_id order by l.poi_id) ids,
   jsonb_object_agg(l.poi_id::text,l.discovery) states
   from public.ec_episode_pois l where l.episode_code=e.code) a
$catalog$;

-- Réutilise l'enregistrement atomique de la 0.16. Une erreur annule tout l'enregistrement.
create or replace function public.ec_save_poi_171(p_id uuid,p_data jsonb,p_private jsonb,p_states jsonb)
returns uuid language plpgsql security invoker set search_path='' as $save$
declare v_id uuid;
begin
 if public.is_gm() is distinct from true or jsonb_typeof(p_states) is distinct from 'object'
    or exists(select from jsonb_each_text(p_states) s where s.value is null
      or s.value not in ('known','visited','hidden','linked'))
 then raise exception 'Accès refusé ou statut invalide'; end if;
 v_id:=public.ec_save_poi(p_id,p_data,p_private,array(select jsonb_object_keys(p_states)));
 update public.ec_episode_pois l set discovery=s.value
 from jsonb_each_text(p_states) s where l.poi_id=v_id and l.episode_code=s.key;
 return v_id;
end $save$;
revoke all on function public.ec_save_poi_171(uuid,jsonb,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.ec_save_poi_171(uuid,jsonb,jsonb,jsonb) to authenticated;
set local role anon;
do $test$
begin
 if exists(select from public.ec_episode_pois where discovery='hidden')
    or exists(select from public.ec_episodes where not published)
    or exists(select from jsonb_array_elements(public.ec_episode_catalog()) e
      cross join lateral jsonb_each_text(e.value->'states') s where s.value='hidden')
    or has_function_privilege(current_user,'public.ec_save_poi_171(uuid,jsonb,jsonb,jsonb)','execute')
 then raise exception 'Échec du contrôle de visibilité joueur'; end if;
end $test$;
reset role;
notify pgrst,'reload schema';
commit;
select 'Extension 0.17.1 installée' as resultat,
 (select count(*) from public.ec_episodes) as scenarios,
 (select count(*) from public.ec_episode_pois) as associations,
 (select count(*) from public.ec_episode_pois where discovery='hidden') as liens_mj;
-- FIN 0.17.1
