-- Emerald City 0.17.2 — un seul import, compatible après 0.16 ou 0.17.1.
-- Les scénarios héritent de la visibilité de leurs POI (publié ET connu/visité).
-- Ne modifie ni les coordonnées, ni les notes MJ, ni le statut publié/standby/MJ.
begin;
set local lock_timeout='8s';
do $guard$
begin
  if to_regprocedure('public.ec_save_poi(uuid,jsonb,jsonb,text[])') is null
     or to_regprocedure('public.ec_episode_catalog()') is null
     or not exists(select from emerald_private.gm_users)
     or (select count(*) from pg_class where oid in ('public.ec_episodes'::regclass,
        'public.ec_episode_pois'::regclass,'public.pois'::regclass,
        'public.poi_private'::regclass) and relrowsecurity)<>4
  then raise exception 'Vérifier le projet Emerald City et son extension 0.16.'; end if;
end $guard$;
lock table public.pois,public.ec_episodes,public.ec_episode_pois in share row exclusive mode;

-- Parse le dernier bloc JSON du descriptif, sans échouer sur le texte libre.
create or replace function public.ec_badge_172(p_text text) returns jsonb
language plpgsql immutable security invoker set search_path='' as $badge$
declare
  sep constant text:=E'\n\n[Emerald City · POI 2075]\n';
  t text:=coalesce(p_text,'');
  n integer:=strpos(reverse(t),reverse(sep));
  j jsonb;
begin
  if n=0 then return null; end if;
  j:=substring(t from length(t)-n+2)::jsonb;
  if jsonb_typeof(j)='object' and jsonb_typeof(j->'visited')='boolean' then return j; end if;
  return null;
exception when invalid_text_representation then return null;
end $badge$;
revoke all on function public.ec_badge_172(text) from public,anon,authenticated;
grant execute on function public.ec_badge_172(text) to anon,authenticated;

create or replace function public.ec_poi_discovered_172(p_text text) returns boolean
language sql immutable security invoker set search_path='' as $known$
  select coalesce(j->'visited'='true'::jsonb or j->'known'='true'::jsonb,false)
  from (select public.ec_badge_172(p_text) j) b
$known$;
revoke all on function public.ec_poi_discovered_172(text) from public,anon,authenticated;
grant execute on function public.ec_poi_discovered_172(text) to anon,authenticated;

-- Normalise le doublon éventuel, même si le SQL 0.17.1 n'a pas été exécuté.
do $fix$
begin
  if exists(select from public.ec_episodes where code='S01E004') then
    if exists(select from public.ec_episodes where code='S01E04') then
      update public.ec_episodes e set title=old.title from public.ec_episodes old
      where old.code='S01E004' and e.code='S01E04' and e.title='';
      if exists(select from information_schema.columns where table_schema='public'
          and table_name='ec_episode_pois' and column_name='discovery') then
        insert into public.ec_episode_pois as dst(episode_code,poi_id,discovery)
          select 'S01E04',poi_id,discovery from public.ec_episode_pois where episode_code='S01E004'
          on conflict(episode_code,poi_id) do update set discovery=
            case when dst.discovery='visited' or excluded.discovery='visited' then 'visited'
                 when dst.discovery='known' or excluded.discovery='known' then 'known'
                 when dst.discovery='linked' or excluded.discovery='linked' then 'linked'
                 else 'hidden' end;
      else
        insert into public.ec_episode_pois(episode_code,poi_id)
          select 'S01E04',poi_id from public.ec_episode_pois where episode_code='S01E004'
          on conflict do nothing;
      end if;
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

-- Reprendre une seule fois les métadonnées des anciens POI de campagne.
-- Les fiches du guide et PJ conservent leurs catégories explicites.
create temporary table ec_172_repair (id uuid primary key, old_desc text, meta jsonb, new_meta jsonb) on commit drop;
do $migration$
declare
  r record;
  j jsonb;
  old_j jsonb;
  keys text[]:=array['goldenlotus','zapnrun','destinyhighclinic','immeubledesbaronssamedi',
    'qgdesbaronssamedi','ancienqgdesbaronssamedi','stjudeshospital','stjudehospital','stjudes',
    'restaurantdesushis','nightingale','westbridgeplaza','nailsalon','silo',
    'specialinvestigationsliaisonoffice','deadsignal','haldenbuilding','cassandrabuilding',
    'boardvellum','dalivia','residencedemartinboard','residencedmartinboard',
    'residencedevanvellum','residencedevansvellum','residencedenadiakessler','residencedisabeltorres',
    'northlinesecuretransitqg','velveteventshospitalityqg'];
  k text;
  campaign boolean;
  personal boolean;
  old_state text;
begin
  -- Le marqueur de version empêche un second import de rétablir les anciennes catégories.
  if to_regprocedure('public.ec_model_172()') is not null then return; end if;
  for r in select p.*, public.ec_badge_172(p.description) as badge,
      exists(select from public.ec_episode_pois l where l.poi_id=p.id) as associated,
      exists(select from public.poi_private n where n.poi_id=p.id and upper(coalesce(n.episode,'')) ~ 'S[0-9]{2,3}E[0-9]{2,3}') as legacy_episode
    from public.pois p
  loop
    old_j:=r.badge;
    k:=regexp_replace(regexp_replace(lower(translate(r.name,'éèêëàâäîïôöùûüçÉÈÊËÀÂÄÎÏÔÖÙÛÜÇ','eeeeaaaiioouuuceeeeaaaiioouuuc')),'[^a-z0-9]','','g'),'^the','');
    j:=coalesce(old_j,jsonb_build_object('visited',false,'known',false,'icon',r.category_code));
    personal:=coalesce(j->>'layer'='players',false) or
      (not(j ? 'layer') and (case when jsonb_typeof(j->'players')='array' then jsonb_array_length(j->'players')>0 else false end));
    campaign:=coalesce(j->'scenario'='true'::jsonb,false) or coalesce(j->>'origin' like 'campaign-%',false)
      or k=any(keys) or (not(j ? 'layer') and not(j ? 'guidePage') and (r.associated or r.legacy_episode));
    if campaign and not personal and (not(j ? 'guidePage') or k=any(keys)) then
      j:=j||jsonb_build_object('layer','campaign');
    elsif not(j ? 'layer') and public.ec_poi_discovered_172(r.description) and not personal then
      j:=j||jsonb_build_object('layer','campaign');
    end if;
    -- Conserve les anciens états explicites par scénario en les reportant sur la fiche.
    if exists(select from information_schema.columns where table_schema='public'
              and table_name='ec_episode_pois' and column_name='discovery') then
      execute 'select discovery from public.ec_episode_pois where poi_id=$1 and discovery in (''visited'',''known'') order by (discovery=''visited'') desc limit 1' into old_state using r.id;
      if old_state='visited' then j:=j||'{"visited":true}'::jsonb;
      elsif old_state='known' then j:=j||'{"known":true}'::jsonb; end if;
    end if;
    -- Les lieux historiques sans bloc JSON étaient déjà considérés connus/visités côté carte.
    if old_j is null and k=any(array['goldenlotus','zapnrun','destinyhighclinic','immeubledesbaronssamedi',
       'qgdesbaronssamedi','ancienqgdesbaronssamedi','stjudeshospital','stjudehospital','stjudes',
       'restaurantdesushis','nightingale','westbridgeplaza','nailsalon','deadsignal','haldenbuilding','cassandrabuilding']) then
      j:=j||'{"visited":true}'::jsonb;
    elsif old_j is null and k=any(array['silo','specialinvestigationsliaisonoffice']) then
      j:=j||'{"known":true}'::jsonb;
    end if;
    if (old_j is not null and j is distinct from old_j)
       or (old_j is null and ((j ? 'layer') or j->'visited'='true'::jsonb or j->'known'='true'::jsonb)) then
      -- Un descriptif contenant un badge illisible reste intact : signalement via la garde.
      if old_j is null and strpos(coalesce(r.description,''),E'\n\n[Emerald City · POI 2075]\n')>0 then
        raise exception 'Badge JSON invalide pour le POI %. Corriger avant import.',r.id;
      end if;
      insert into ec_172_repair values(r.id,coalesce(r.description,''),old_j,j);
    end if;
  end loop;
end $migration$;

update public.pois p set description=
  (case when r.meta is null then r.old_desc else left(r.old_desc,
    length(r.old_desc)-strpos(reverse(r.old_desc),reverse(E'\n\n[Emerald City · POI 2075]\n'))-length(E'\n\n[Emerald City · POI 2075]\n')+1) end)
  ||E'\n\n[Emerald City · POI 2075]\n'||r.new_meta::text
from ec_172_repair r where p.id=r.id;

-- Accès sécurisé : les liens n'interrogent plus ec_episodes, ce qui évite toute
-- récursion RLS. Un scénario est lisible seulement si au moins un lien l'est.
alter policy links_read on public.ec_episode_pois using (
 exists(select from public.pois p where p.id=poi_id and p.status='published'
   and public.ec_poi_discovered_172(p.description)));
alter policy episodes_read on public.ec_episodes using (
 exists(select from public.ec_episode_pois l where l.episode_code=code));

create or replace function public.ec_episode_catalog() returns jsonb
language sql stable security invoker set search_path='' as $catalog$
 select coalesce(jsonb_agg(jsonb_build_object(
   'code',e.code,'title',e.title,'published',true,'model','poi',
   'pois',coalesce((select jsonb_agg(l.poi_id order by l.poi_id) from public.ec_episode_pois l
      where l.episode_code=e.code),'[]'::jsonb)) order by e.code),'[]'::jsonb)
 from public.ec_episodes e
$catalog$;

create or replace function public.ec_model_172() returns text
language sql immutable security invoker set search_path='' as $$select 'poi'::text$$;
revoke all on function public.ec_model_172() from public,anon,authenticated;
grant execute on function public.ec_model_172() to anon,authenticated;

-- Le rôle visiteur ne doit lire aucun lien dont le lieu est privé ou inconnu.
set local role anon;
do $test$
begin
  if exists(select from public.ec_episode_pois l left join public.pois p on p.id=l.poi_id
      where p.id is null or p.status<>'published' or not public.ec_poi_discovered_172(p.description))
     or exists(select from public.ec_episodes e where not exists(
      select from public.ec_episode_pois l where l.episode_code=e.code))
     or has_function_privilege(current_user,'public.ec_save_poi(uuid,jsonb,jsonb,text[])','execute')
  then raise exception 'Échec du contrôle de visibilité joueur'; end if;
end $test$;
reset role;
set local role authenticated;
set local "request.jwt.claim.sub"='00000000-0000-4000-8000-000000000099';
set local "request.jwt.claims"='{"role":"authenticated","sub":"00000000-0000-4000-8000-000000000099"}';
do $test$
begin
  if public.is_gm() is distinct from false
     or exists(select from public.ec_episode_pois l left join public.pois p on p.id=l.poi_id
      where p.id is null or p.status<>'published' or not public.ec_poi_discovered_172(p.description))
     or exists(select from public.ec_episodes e where not exists(
      select from public.ec_episode_pois l where l.episode_code=e.code))
  then raise exception 'Échec du contrôle joueur authentifié'; end if;
end $test$;
reset role;
notify pgrst,'reload schema';
select 'Extension 0.17.2 installée' as resultat,
  (select count(*) from ec_172_repair) as fiches_corrigees,
  (select count(*) from public.ec_episodes) as scenarios,
  (select count(*) from public.ec_episode_pois) as associations;
commit;
-- FIN 0.17.2
