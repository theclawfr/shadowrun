-- Emerald City 0.17.3 | Supabase SQL Editor | après 0.17.2
-- Exécuter le fichier entier jusqu'au repère FIN. Une transaction.
-- Catalogue, visites individuelles, images privées et 25 rattachements attendus.
-- Conserve les statuts existants. Quatre nouveaux lieux publiés, dont deux pour Stardust.
begin;
set local lock_timeout='8s';
do $guard$
begin
 if to_regprocedure('public.ec_model_172()') is null
    or to_regprocedure('public.ec_save_poi(uuid,jsonb,jsonb,text[])') is null
    or not exists(select from emerald_private.gm_users)
    or (select count(*) from pg_class where oid in ('public.ec_episodes'::regclass,
        'public.ec_episode_pois'::regclass,'public.pois'::regclass,
        'public.poi_private'::regclass,'storage.objects'::regclass) and relrowsecurity)<>5
 then raise exception 'Vérifier le projet Emerald City, la version 0.17.2 et Storage avec RLS.'; end if;
end $guard$;
lock table public.pois,public.ec_episodes,public.ec_episode_pois,public.poi_private in share row exclusive mode;

-- Le code INT- est interne. Les joueurs voient « Interlude · titre ».
alter table public.ec_episodes drop constraint if exists ec_episodes_code_check;
alter table public.ec_episodes drop constraint if exists ec_episode_canonical;
do $format$
begin
 if not exists(select from pg_constraint where conrelid='public.ec_episodes'::regclass and conname='ec_format_173') then
  alter table public.ec_episodes add constraint ec_format_173 check(
    code ~ '^S([0-9]{2}|[1-9][0-9]{2})E([0-9]{2}|[1-9][0-9]{2})$'
    or (code ~ '^INT-[A-Z0-9]{1,48}$' and btrim(title)<>'')) not valid;
 end if;
end $format$;

-- Édition atomique. Le changement de code suit la FK ON UPDATE CASCADE de la 0.16.
create or replace function public.ec_save_episode_173(
 p_old text,p_code text,p_title text,p_pois uuid[],p_previous uuid[])
returns void language plpgsql security invoker set search_path='' as $save$
declare current_ids uuid[];
begin
 if public.is_gm() is distinct from true or p_pois is null or p_previous is null
    or p_code is null or array_position(p_pois,null::uuid) is not null
 then raise exception 'Accès refusé ou sélection incomplète.'; end if;
 if p_old is null then
   insert into public.ec_episodes(code,title) values(p_code,btrim(coalesce(p_title,'')));
 else
   perform 1 from public.ec_episodes where code=p_old for update;
   if not found then raise exception 'Scénario absent. Actualiser le registre.'; end if;
   select coalesce(array_agg(poi_id),'{}'::uuid[]) into current_ids
    from public.ec_episode_pois where episode_code=p_old;
   if not (current_ids @> p_previous and current_ids <@ p_previous) then
    raise exception 'Associations modifiées ailleurs. Actualiser le registre avant de continuer.';
   end if;
   update public.ec_episodes set code=p_code,title=btrim(coalesce(p_title,'')) where code=p_old;
 end if;
 delete from public.ec_episode_pois where episode_code=p_code and not (poi_id=any(p_pois));
 insert into public.ec_episode_pois(episode_code,poi_id)
   select p_code,v from unnest(p_pois) u(v) on conflict do nothing;
end $save$;
revoke all on function public.ec_save_episode_173(text,text,text,uuid[],uuid[]) from public,anon,authenticated;
grant execute on function public.ec_save_episode_173(text,text,text,uuid[],uuid[]) to authenticated;

-- Un objet WebP individuel, JPEG si WebP indisponible. Aucun accès public au bucket par URL permanente.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 values('ec-poi-173','ec-poi-173',false,4194304,array['image/webp','image/jpeg']) on conflict(id) do nothing;
do $storage$
begin
 if not exists(select from storage.buckets where id='ec-poi-173' and name=id and public=false
    and file_size_limit=4194304 and allowed_mime_types=array['image/webp','image/jpeg'])
 then raise exception 'Bucket ec-poi-173 déjà présent avec une autre configuration.'; end if;
end $storage$;

-- La table pois applique déjà sa propre RLS. Les deux rôles peuvent lire un
-- objet rattaché à un POI publié. Le MJ peut aussi lire ses images non liées.
create or replace function public.ec_art_visible_173(p_key text)
returns boolean language sql stable security invoker set search_path='' as $visible$
 select exists(select from public.pois p where p.status='published'
  and (public.ec_badge_172(p.description)->>'photo')=p_key)
$visible$;
revoke all on function public.ec_art_visible_173(text) from public,anon,authenticated;
grant execute on function public.ec_art_visible_173(text) to anon,authenticated;
drop policy if exists ec_art_read_173 on storage.objects;
drop policy if exists ec_art_mj_173 on storage.objects;
drop policy if exists ec_art_anon_limit_173 on storage.objects;
drop policy if exists ec_art_member_limit_173 on storage.objects;
drop policy if exists ec_art_insert_limit_173 on storage.objects;
drop policy if exists ec_art_delete_limit_173 on storage.objects;
drop policy if exists ec_art_update_limit_173 on storage.objects;
create policy ec_art_read_173 on storage.objects for select to anon,authenticated
 using(bucket_id='ec-poi-173' and public.ec_art_visible_173(name));
create policy ec_art_mj_173 on storage.objects for all to authenticated
 using(bucket_id='ec-poi-173' and (select public.is_gm()))
 with check(bucket_id='ec-poi-173' and (select public.is_gm()));
-- Les politiques restrictives ne changent rien pour les autres buckets.
create policy ec_art_anon_limit_173 on storage.objects as restrictive for select to anon
 using(bucket_id<>'ec-poi-173' or public.ec_art_visible_173(name));
create policy ec_art_member_limit_173 on storage.objects as restrictive for select to authenticated
 using(bucket_id<>'ec-poi-173' or (select public.is_gm()) or public.ec_art_visible_173(name));
create policy ec_art_insert_limit_173 on storage.objects as restrictive for insert to anon,authenticated
 with check(bucket_id<>'ec-poi-173' or (name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}[.](webp|jpg)$'
 and case when current_user='authenticated' then public.is_gm() else false end));
create policy ec_art_delete_limit_173 on storage.objects as restrictive for delete to anon,authenticated
 using(bucket_id<>'ec-poi-173' or (case when current_user='authenticated' then public.is_gm() else false end
 and not exists(select from public.pois p where public.ec_badge_172(p.description)->>'photo'=storage.objects.name)));
create policy ec_art_update_limit_173 on storage.objects as restrictive for update to anon,authenticated
 using(bucket_id<>'ec-poi-173') with check(bucket_id<>'ec-poi-173');

-- Rapprochement par identifiant, origine ou nom exact normalisé. Jamais de recherche floue.
create temp table ec_plan173(
 k text primary key, ep text, label text, preferred uuid, aliases text[],
 city text, area text, lat float8, lng float8, icon text, body text, memo text,
 matched uuid unique, outcome text
) on commit drop;
insert into ec_plan173(k,ep,label,preferred,aliases) values
 ('dead','S01E00','The Dead Signal',null,null),
 ('lotus','S01E00','Golden Lotus','483232c0-e00a-5464-942f-3979f1707e73',null),
 ('hole','S01E01','Renton Hole in the Wall','b3f24a58-ead6-51bf-ac70-ca1562369c2d',array['holeinthewall']),
 ('destiny','S01E01','Destiny High Clinic','83bebec8-973a-5e56-a126-a6142b126843',null),
 ('samedi','S01E01','Immeuble des Barons Samedi','0c9e7357-db14-53db-bd8c-9bfdfa701448',array['qgdesbaronssamedi','ancienqgdesbaronssamedi']),
 ('sushi','S01E02','Kome Sushi Bar','7fa68af8-ac4a-57e0-9e5b-2d7f52528efd',array['restaurantdesushis','restaurantdesushi']),
 ('night','S01E02','The Nightingale','8bb5a1fd-5007-5815-89ba-c2653d3c0b27',null),
 ('west','S01E02','Westbridge Plaza','5c71dee3-1afa-54b1-8e1c-b6f7e7a93cd7',null),
 ('nails','S01E02','Nail Salon','655833b5-2504-5bd0-9f04-78f349aeb5dc',null),
 ('mercer','S01E02','Mercer Works',null,null),
 ('silo','S01E02','SILO','e5d92643-a2ad-50d0-9c78-3d2cf1e0770e',array['specialinvestigationsliaisonoffice']),
 ('jude','S01E03','St Jude’s Hospital','51c733a0-a09d-5ce0-9eec-ef12d80a1ae2',array['stjudes','stjudehospital','saintjudeshospital']),
 ('halden','S01E03','Halden Building',null,null),
 ('redline','S01E03','Redline Gas Station',null,null),
 ('livia','S01E04','Da Livia',null,array['ristorantedalivia']),
 ('meridian','S01E04','Meridian House',null,null),
 ('board','S01E04','Board & Vellum',null,array['boardandvellum']),
 ('martin','S01E04','Résidence de Martin Board','ad974ce2-985a-4bdb-b536-2c575cf63ab1',array['residencedmartinboard','maisondeboard']),
 ('evan','S01E04','Résidence d’Evan Vellum','ad974ce2-985a-4bdb-b536-2c575cf63ab2',array['residencedevansvellum']),
 ('nadia','S01E04','Résidence de Nadia Kessler','ad974ce2-985a-4bdb-b536-2c575cf63ab3',null),
 ('isabel','S01E04','Résidence d’Isabel Torres','ad974ce2-985a-4bdb-b536-2c575cf63ab4',null),
 ('northline','S01E04','Northline Secure Transit — QG','ad974ce2-985a-4bdb-b536-2c575cf63ab5',array['northlinesecuretransit','northlinetransit']),
 ('velvet','S01E04','Velvet Events & Hospitality — QG','ad974ce2-985a-4bdb-b536-2c575cf63ab6',array['velveteventshospitality']),
 ('lazy','INT-STARDUST','The Lazy Motherfucker',null,null),
 ('room','INT-STARDUST','The Velvet Room',null,null);

update ec_plan173 set body=$txt$Installé dans un ancien bâtiment commercial, le Hole in the Wall doit son nom à une explosion qui a éventré l'un de ses murs. Plutôt que de le reconstruire, le propriétaire a consolidé l'ouverture et l'a transformée en passage vers une seconde salle. Les traces de l'explosion sont toujours visibles et font partie du décor.

Sans être exclusivement réservé aux shadowrunners, l'établissement est bien connu dans les ombres. Mercenaires, fixers, petits trafiquants et habitués du quartier s'y côtoient dans une ambiance décontractée. Le personnel est discret, les consommations abordables et les clients suffisamment intelligents pour ne pas écouter les conversations des tables voisines.

Une vieille enseigne lumineuse représente un mur de briques éventré, avec le nom du bar inscrit au milieu de la brèche.$txt$ where k='hole';
update ec_plan173 set body=$txt$Bar à sushis de gamme intermédiaire, proposant une cuisine japonaise traditionnelle à des prix raisonnables. Décoration sobre, comptoir ouvert sur la cuisine et quelques alcôves permettant de discuter tranquillement. L'établissement reste ouvert tard dans la nuit.$txt$ where k='sushi';
update ec_plan173 set memo='S01E02 · Premier relais, parking de service. Propriété de Cassandra.' where k='west';
update ec_plan173 set body=$txt$Petit salon de manucure à la devanture vieillissante, installé au rez-de-chaussée d'un immeuble commercial. Une enseigne lumineuse aux couleurs pastel contraste avec l'aspect décrépit de la rue.$txt$,
 memo='S01E02 · Cercle de jeu clandestin lié aux Yakuzas dans les salles du fond.' where k='nails';
update ec_plan173 set city='downtown',area='interbay',lat=47.6442,lng=-122.3770,icon='building',
 body=$txt$Petit ensemble immobilier en cours de réhabilitation. Une cour de service et des locaux techniques desservent plusieurs bâtiments partiellement inoccupés.$txt$,
 memo='S01E02 · Deuxième relais. Propriété de Cassandra.' where k='mercer';
update ec_plan173 set city='redmond',area='redmond-hollywood',lat=47.716,lng=-122.138,icon='service',
 body=$txt$Ancienne station-service abandonnée depuis plusieurs décennies. Les pompes éventrées subsistent sous un auvent métallique rouillé, tandis que les vitrines de la boutique sont condamnées par des plaques de tôle. Le terrain, envahi par la végétation et jonché de débris, sert occasionnellement de lieu de rendez-vous discret.$txt$,
 memo='S01E03 · Rendez-vous des Brain Eaters après la libération de Matteo. Compter une vingtaine de minutes de route depuis St Jude en jeu.' where k='redline';
update ec_plan173 set city='downtown',area='capitol-hill',lat=47.6158,lng=-122.3190,icon='bar',
 body=$txt$Salle de concert underground accueillant des artistes indépendants de la scène alternative de Seattle. Installée dans un ancien bâtiment industriel reconverti, elle dispose d'une grande salle de concert, d'un bar et de loges accessibles par une entrée latérale. L'établissement accueille notamment des artistes de la scène J-pop underground, comme Yuki Stardust.$txt$ where k='lazy';
update ec_plan173 set city='downtown',area='capitol-hill',lat=47.6168,lng=-122.3230,icon='building',
 body=$txt$Loft aménagé dans un ancien atelier, loué pour des soirées privées, des événements artistiques et des afters. L'intérieur mêle briques apparentes, mobilier dépareillé, installations lumineuses et équipements audio haut de gamme. Fréquenté par des musiciens, des artistes et des figures de la scène alternative de Seattle.$txt$ where k='room';

-- Instantané réservé à l'administrateur SQL. L'import de contenu est appliqué une seule fois.
create table if not exists emerald_private.ec_snapshot_173(
 item text primary key, poi_id uuid, before_poi jsonb, before_private jsonb, before_links jsonb,
 outcome text not null, saved_at timestamptz not null default now()
);
alter table emerald_private.ec_snapshot_173 enable row level security;
revoke all on emerald_private.ec_snapshot_173 from public,anon,authenticated;

create or replace function pg_temp.ec_key173(t text) returns text
language sql immutable as $key$
 select regexp_replace(regexp_replace(translate(lower(t),'éèêëàâîïôùûç','eeeeaaiiouuc'),'[^a-z0-9]','','g'),'^the','')
$key$;

do $seed$
declare
 sep constant text:=E'\n\n[Emerald City · POI 2075]\n';
 r record;
 ids uuid[];
 target uuid;
 j jsonb;
 old_badge jsonb;
 descr text;
 msg text;
 original public.pois%rowtype;
begin
 if exists(select from emerald_private.ec_snapshot_173 where item='@catalogue') then
   update ec_plan173 a set matched=s.poi_id,outcome=s.outcome from emerald_private.ec_snapshot_173 s where a.k=s.item;
   return;
 end if;
 if (select count(*) from ec_plan173)<>25 or (select count(*) from ec_plan173 where city is not null)<>4
 then raise exception 'Plan incomplet.'; end if;
 insert into emerald_private.ec_snapshot_173(item,before_links,outcome)
 select '@catalogue',jsonb_agg(to_jsonb(e)),'Avant import' from public.ec_episodes e;
 insert into public.ec_episodes as e(code,title) values
   ('S01E00',''),('S01E01',''),('S01E02','Don’t Fear the Reaper'),('S01E03','Gimme Shelter'),
   ('S01E04','Time Is Running Out'),('INT-STARDUST','Stardust')
 on conflict(code) do update set title=excluded.title where btrim(e.title)='' and excluded.title<>'';

 for r in select * from ec_plan173 order by ep,k loop
  select array_agg(p.id) into ids from public.pois p
   where p.id=r.preferred or public.ec_badge_172(p.description)->>'origin'=('campaign-'||r.k)
    or pg_temp.ec_key173(p.name)=pg_temp.ec_key173(r.label)
    or pg_temp.ec_key173(p.name)=any(r.aliases);
  if coalesce(cardinality(ids),0)>1 or (ids is null and r.city is null) then
    msg:=case when ids is null then 'Introuvable' else 'Plusieurs fiches' end;
    update ec_plan173 set outcome=msg where k=r.k;
    insert into emerald_private.ec_snapshot_173(item,outcome) values(r.k,msg);
    continue;
  end if;
  target:=ids[1];
  if target is null then
   j:=jsonb_build_object('visited',true,'known',false,'layer','campaign','scenario',true,
                         'icon',r.icon,'origin','campaign-'||r.k);
   if r.city='redmond' then j:=j||jsonb_build_object('localArea',r.area); end if;
   if r.ep='INT-STARDUST' then j:=j||'{"visitors":["vesper","silk"]}'::jsonb; end if;
   insert into public.pois(name,category_code,district_code,neighborhood_code,latitude,longitude,description,status)
     values(r.label,r.icon,r.city,case when r.city='downtown' then r.area end,
       r.lat,r.lng,r.body||sep||j::text,'published') returning id into target;
   msg:='Créé';
   insert into emerald_private.ec_snapshot_173(item,poi_id,outcome) values(r.k,target,msg);
  else
   select * into strict original from public.pois where id=target;
   msg:='Repris';
   insert into emerald_private.ec_snapshot_173(item,poi_id,before_poi,before_private,before_links,outcome)
    values(r.k,target,to_jsonb(original),(select to_jsonb(n) from public.poi_private n where n.poi_id=target),
     (select jsonb_agg(to_jsonb(l)) from public.ec_episode_pois l where l.poi_id=target),msg);
   old_badge:=public.ec_badge_172(original.description);
   if old_badge is null and strpos(original.description,sep)>0 then
    raise exception 'Bloc JSON illisible pour %. Aucun changement enregistré.',original.name;
   end if;
   j:=coalesce(old_badge,'{"visited":false,"known":false}'::jsonb);
   descr:=case when old_badge is null then original.description
    else left(original.description,length(original.description)-strpos(reverse(original.description),reverse(sep))-length(sep)+1) end;
   if coalesce(j->>'layer','')<>'players' then j:=j||'{"layer":"campaign"}'::jsonb; end if;
   if r.ep<>'S01E04' then j:=j||'{"visited":true}'::jsonb; end if;
   if r.ep='INT-STARDUST' then j:=j||'{"visitors":["vesper","silk"]}'::jsonb; end if;
   if r.k='nails' then j:=j-'localArea'; end if;
   if r.k in ('sushi','nails','hole') or btrim(descr)='' then descr:=coalesce(r.body,descr); end if;
   update public.pois set description=descr||sep||j::text,
    name=case when r.k='sushi' then r.label else name end,
    latitude=case when r.k='nails' then 47.5982 else latitude end,
    longitude=case when r.k='nails' then -122.3318 else longitude end,
    district_code=case when r.k='nails' then 'downtown' else district_code end,
    neighborhood_code=case when r.k='nails' then 'pioneer-square' else neighborhood_code end
    where id=target;
  end if;
  if r.memo is not null then
   insert into public.poi_private as n(poi_id,notes) values(target,r.memo)
   on conflict(poi_id) do update set notes=concat_ws(E'\n',nullif(n.notes,''),excluded.notes)
     where strpos(n.notes,excluded.notes)=0;
  end if;
  insert into public.ec_episode_pois(episode_code,poi_id) values(r.ep,target) on conflict do nothing;
  update ec_plan173 set matched=target,outcome=msg where k=r.k;
 end loop;
 if exists(select from ec_plan173 a where a.matched is not null and not exists(
    select from public.ec_episode_pois l where l.episode_code=a.ep and l.poi_id=a.matched))
 then raise exception 'Association manquante. Annulation de la transaction.'; end if;
 if exists(select from emerald_private.ec_snapshot_173 s join public.pois p on p.id=s.poi_id
    where s.before_poi is not null and (p.status<>s.before_poi->>'status'
    or (s.item<>'nails' and (p.latitude<>(s.before_poi->>'latitude')::float8 or p.longitude<>(s.before_poi->>'longitude')::float8))
    or (s.before_poi->>'discord_url') is distinct from p.discord_url))
 then raise exception 'Modification inattendue du statut, de la position ou du lien Discord.'; end if;
end $seed$;

create or replace function public.ec_model_173() returns boolean
language sql stable security invoker set search_path='' as $$select true$$;
revoke all on function public.ec_model_173() from public,anon,authenticated;
grant execute on function public.ec_model_173() to authenticated;

-- Vérifications en tant que visiteur puis compte sans droits MJ.
set local role anon;
do $anon$
begin
 if has_function_privilege(current_user,'public.ec_save_episode_173(text,text,text,uuid[],uuid[])','execute')
  or exists(select from public.ec_episode_pois l left join public.pois p on p.id=l.poi_id
      where p.id is null or p.status<>'published' or not public.ec_poi_discovered_172(p.description))
  or exists(select from storage.objects o where bucket_id='ec-poi-173' and not public.ec_art_visible_173(o.name))
 then raise exception 'Échec du contrôle de la vue joueur.'; end if;
end $anon$;
reset role;
set local role authenticated;
set local "request.jwt.claim.sub"='00000000-0000-4000-8000-000000000099';
set local "request.jwt.claims"='{"role":"authenticated","sub":"00000000-0000-4000-8000-000000000099"}';
do $member$
begin
 if public.is_gm() is distinct from false or exists(select from storage.objects o
    where bucket_id='ec-poi-173' and not public.ec_art_visible_173(o.name))
 then raise exception 'Échec du contrôle du compte non MJ.'; end if;
end $member$;
reset role;
notify pgrst,'reload schema';
select case when grouping(ep)=1 then 'TOTAL' when ep='INT-STARDUST' then 'Interlude · Stardust' else ep end as reference,
 count(*) as attendus, count(*) filter(where outcome='Créé') as crees,
 count(*) filter(where outcome='Repris') as repris, count(matched) as rattaches_a_import,
 coalesce(string_agg(label||' ('||outcome||')',', ' order by label) filter(where matched is null),'—') as a_verifier
from ec_plan173 group by rollup(ep) order by grouping(ep),ep like 'INT-%',ep;
commit;
-- FIN 0.17.3
