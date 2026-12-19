-- EMERALD CITY / 2075 — Installation Supabase v1
-- A executer une seule fois dans le SQL Editor du NOUVEAU projet.
-- Transaction atomique : une erreur empêche la validation.
-- Aucun mot de passe ni clé secrète n'est nécessaire.
begin;

-- 1. Liste des MJ, isolée du Data API.
create schema emerald_private;
revoke all on schema emerald_private from public, anon, authenticated;
grant usage on schema emerald_private to authenticated;

create table emerald_private.gm_users (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table emerald_private.gm_users enable row level security;
revoke all on emerald_private.gm_users from public, anon, authenticated;

-- L'identifiant doit correspondre au compte déjà créé dans Authentication.
insert into emerald_private.gm_users (user_id)
values ('139e8687-3b74-4c66-8812-9204ad0a1e27');

create function emerald_private.is_gm()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from emerald_private.gm_users
    where user_id = (select auth.uid())
  );
$$;

revoke all on function emerald_private.is_gm() from public, anon, authenticated;
grant execute on function emerald_private.is_gm() to authenticated;

-- RPC appelé après connexion pour vérifier le statut MJ.
create function public.is_gm()
returns boolean
language sql stable security invoker
set search_path = ''
as $$ select emerald_private.is_gm(); $$;

revoke all on function public.is_gm() from public, anon, authenticated;
grant execute on function public.is_gm() to authenticated;

-- 2. Données publiques : aucun secret ni note MJ dans ces champs.
create table public.districts (
  code text primary key,
  name text not null,
  description text not null default '',
  discord_url text check (
    discord_url is null or discord_url ~ '^https://(discord[.]com|discordapp[.]com)/channels/[0-9]+/[0-9]+(/[0-9]+)?$'
  )
);

create table public.neighborhoods (
  code text primary key,
  district_code text not null references public.districts(code),
  name text not null,
  description text not null default '',
  discord_url text check (
    discord_url is null or discord_url ~ '^https://(discord[.]com|discordapp[.]com)/channels/[0-9]+/[0-9]+(/[0-9]+)?$'
  ),
  unique (district_code, code)
);

create table public.poi_categories (
  code text primary key check (code ~ '^[a-z0-9][-a-z0-9_]*$'),
  name text not null check (length(btrim(name)) > 0),
  icon text not null default 'map-pin',
  color text not null default '#E5E65D' check (color ~ '^#[0-9A-Fa-f]{6}$')
);

create table public.pois (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) > 0),
  category_code text not null references public.poi_categories(code),
  district_code text references public.districts(code),
  neighborhood_code text,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  address text not null default '',
  description text not null default '',
  discord_url text check (
    discord_url is null or discord_url ~ '^https://(discord[.]com|discordapp[.]com)/channels/[0-9]+/[0-9]+(/[0-9]+)?$'
  ),
  status text not null default 'classified'
    check (status in ('classified', 'standby', 'published')),
  created_at timestamptz not null default now(),
  check (neighborhood_code is null or district_code is not null),
  foreign key (district_code, neighborhood_code)
    references public.neighborhoods(district_code, code)
);
create index pois_status_idx on public.pois(status);
create index pois_district_idx on public.pois(district_code);
create index pois_category_idx on public.pois(category_code);

-- Données confidentielles : ne deviennent JAMAIS publiques,
-- même lorsque le POI correspondant est publié.
create table public.poi_private (
  poi_id uuid primary key references public.pois(id) on delete cascade,
  episode text not null default '',
  notes text not null default '',
  discord_url text check (
    discord_url is null or discord_url ~ '^https://(discord[.]com|discordapp[.]com)/channels/[0-9]+/[0-9]+(/[0-9]+)?$'
  )
);

-- 3. Permissions explicites. RLS est obligatoire pour ces cinq tables.
grant usage on schema public to anon, authenticated;
alter table public.districts enable row level security;
alter table public.neighborhoods enable row level security;
alter table public.poi_categories enable row level security;
alter table public.pois enable row level security;
alter table public.poi_private enable row level security;

revoke all on public.districts, public.neighborhoods, public.poi_categories,
  public.pois, public.poi_private from public, anon, authenticated;

grant select on public.districts, public.neighborhoods,
  public.poi_categories, public.pois to anon, authenticated;
-- Tracés fixes : le MJ édite les métadonnées, pas les identifiants géographiques.
grant update (description, discord_url) on public.districts, public.neighborhoods to authenticated;
grant insert, update, delete on public.poi_categories, public.pois to authenticated;
grant select, insert, update, delete on public.poi_private to authenticated;

create policy districts_read on public.districts for select
  to anon, authenticated using (true);
create policy neighborhoods_read on public.neighborhoods for select
  to anon, authenticated using (true);
create policy categories_read on public.poi_categories for select
  to anon, authenticated using (true);
create policy pois_published_read on public.pois for select
  to anon, authenticated using (status = 'published');

create policy districts_gm_edit on public.districts for update to authenticated
  using ((select emerald_private.is_gm()))
  with check ((select emerald_private.is_gm()));
create policy neighborhoods_gm_edit on public.neighborhoods for update to authenticated
  using ((select emerald_private.is_gm()))
  with check ((select emerald_private.is_gm()));
create policy categories_gm_manage on public.poi_categories for all to authenticated
  using ((select emerald_private.is_gm()))
  with check ((select emerald_private.is_gm()));
create policy pois_gm_manage on public.pois for all to authenticated
  using ((select emerald_private.is_gm()))
  with check ((select emerald_private.is_gm()));
create policy private_gm_manage on public.poi_private for all to authenticated
  using ((select emerald_private.is_gm()))
  with check ((select emerald_private.is_gm()));

-- 4. Synchronisation des identifiants avec Emerald City v0.4.
insert into public.districts (code, name) values
  ('everett', 'Everett'),
  ('snohomish', 'Snohomish'),
  ('downtown', 'Downtown'),
  ('bellevue', 'Bellevue'),
  ('redmond', 'Redmond'),
  ('renton', 'Renton'),
  ('auburn', 'Auburn'),
  ('tacoma', 'Tacoma'),
  ('puyallup', 'Puyallup'),
  ('fort-lewis', 'Fort Lewis'),
  ('council-island', 'Council Island'),
  ('outremer', 'Outremer');

insert into public.neighborhoods (code, district_code, name) values
  ('denny-triangle', 'downtown', 'Denny Triangle'),
  ('denny-east', 'downtown', 'Denny East'),
  ('seattle-center', 'downtown', 'Seattle Center'),
  ('elven-district', 'downtown', 'Elven District'),
  ('belltown', 'downtown', 'Belltown'),
  ('pike-waterfront', 'downtown', 'Pike Place & Waterfront'),
  ('downtown-core', 'downtown', 'Downtown Core'),
  ('pioneer-square', 'downtown', 'Pioneer Square'),
  ('international-district', 'downtown', 'International District'),
  ('first-hill', 'downtown', 'First Hill'),
  ('capitol-hill', 'downtown', 'Capitol Hill'),
  ('queen-anne', 'downtown', 'Queen Anne'),
  ('interbay', 'downtown', 'Interbay'),
  ('magnolia', 'downtown', 'Magnolia'),
  ('ballard', 'downtown', 'Ballard'),
  ('university-district', 'downtown', 'University District'),
  ('sodo', 'downtown', 'SODO'),
  ('georgetown', 'downtown', 'Georgetown'),
  ('beacon-hill', 'downtown', 'Beacon Hill'),
  ('rainier-valley', 'downtown', 'Rainier Valley'),
  ('west-seattle', 'downtown', 'West Seattle'),
  ('fremont', 'downtown', 'Fremont'),
  ('wallingford', 'downtown', 'Wallingford'),
  ('phinney-ridge', 'downtown', 'Phinney Ridge'),
  ('green-lake', 'downtown', 'Green Lake'),
  ('ravenna', 'downtown', 'Ravenna'),
  ('wedgwood', 'downtown', 'Wedgwood / View Ridge'),
  ('crown-hill', 'downtown', 'Crown Hill'),
  ('greenwood', 'downtown', 'Greenwood'),
  ('maple-leaf', 'downtown', 'Maple Leaf'),
  ('broadview', 'downtown', 'Broadview'),
  ('bitter-lake', 'downtown', 'Bitter Lake'),
  ('northgate', 'downtown', 'Northgate'),
  ('lake-city', 'downtown', 'Lake City');

-- Catégories initiales publiques, modifiables depuis le futur Command Center.
insert into public.poi_categories (code, name, icon, color) values
  ('building', 'Immeuble', 'building-2', '#E5E65D'),
  ('corporation', 'Entreprise / Corporation', 'briefcase-business', '#00D990'),
  ('bar', 'Bar / Restaurant', 'wine', '#B28CDA'),
  ('landmark', 'Site emblématique', 'landmark', '#60C5D8'),
  ('service', 'Service', 'wrench', '#B88746'),
  ('other', 'Autre', 'map-pin', '#A4B8C0');

-- 5. Tests automatiques, avec données fictives et rollback.
-- Les trois POI et leurs notes ne sont pas conservés.
savepoint emerald_test;

insert into public.pois
  (id, name, category_code, latitude, longitude, status) values
  ('00000000-0000-4000-8000-000000000001', '__test_public', 'other', 47.60, -122.33, 'published'),
  ('00000000-0000-4000-8000-000000000002', '__test_secret', 'other', 47.60, -122.33, 'classified'),
  ('00000000-0000-4000-8000-000000000003', '__test_standby', 'other', 47.60, -122.33, 'standby');
insert into public.poi_private (poi_id, notes) values
  ('00000000-0000-4000-8000-000000000001', '__test_notes_sur_poi_public'),
  ('00000000-0000-4000-8000-000000000002', '__test_notes_sur_poi_secret');

-- Visiteur anonyme.
set local role anon;
set local "request.jwt.claim.sub" = '';
set local "request.jwt.claims" = '{"role":"anon"}';

do $test$
begin
  if (select count(*) from public.pois) <> 1
     or not exists (select 1 from public.pois where name = '__test_public') then
    raise exception 'ECHEC : filtrage visiteur anonyme';
  end if;
  if has_table_privilege(current_user, 'public.poi_private', 'SELECT')
     or has_table_privilege(current_user, 'public.pois', 'INSERT,UPDATE,DELETE')
     or has_schema_privilege(current_user, 'emerald_private', 'USAGE') then
    raise exception 'ECHEC : privilèges visiteur anonyme';
  end if;
end;
$test$;

-- Utilisateur connecté, NON MJ (identité fictive, aucun compte créé).
reset role;
set local role authenticated;
set local "request.jwt.claim.sub" = '00000000-0000-4000-8000-000000000099';
set local "request.jwt.claims" = '{"role":"authenticated","sub":"00000000-0000-4000-8000-000000000099"}';

do $test$
begin
  if public.is_gm() is distinct from false then
    raise exception 'ECHEC : élévation de privilèges';
  end if;
  if (select count(*) from public.pois) <> 1
     or not exists (select 1 from public.pois where name = '__test_public')
     or exists (select 1 from public.poi_private) then
    raise exception 'ECHEC : fuite de données vers non-MJ';
  end if;
  if has_table_privilege(current_user, 'emerald_private.gm_users', 'SELECT,INSERT,UPDATE,DELETE') then
    raise exception 'ECHEC : accès à la liste des MJ';
  end if;
  update public.pois set status = 'classified' where name = '__test_public';
  if found then
    raise exception 'ECHEC : modification POI par non-MJ';
  end if;
  delete from public.pois where name = '__test_public';
  if found then
    raise exception 'ECHEC : suppression POI par non-MJ';
  end if;
  update public.neighborhoods set description = '__test_interdit' where code = 'downtown-core';
  if found then
    raise exception 'ECHEC : modification quartier par non-MJ';
  end if;
  update public.poi_private set notes = '__test_interdit';
  if found then
    raise exception 'ECHEC : écriture notes par non-MJ';
  end if;
  update public.poi_categories set name = '__test_interdit' where code = 'other';
  if found then
    raise exception 'ECHEC : modification categorie par non-MJ';
  end if;
  begin
    insert into public.poi_private (poi_id, notes)
    values ('00000000-0000-4000-8000-000000000003', '__test_interdit');
    raise exception 'ECHEC : création notes par non-MJ';
  exception when insufficient_privilege then
    null;
  end;
  begin
    insert into public.pois (name, category_code, latitude, longitude)
    values ('__test_interdit', 'other', 47.60, -122.33);
    raise exception 'ECHEC : création POI par non-MJ';
  exception when insufficient_privilege then
    null; -- refus attendu par RLS
  end;
end;
$test$;

-- MJ autorisé : lecture, notes, publication et écriture.
reset role;
set local role authenticated;
set local "request.jwt.claim.sub" = '139e8687-3b74-4c66-8812-9204ad0a1e27';
set local "request.jwt.claims" = '{"role":"authenticated","sub":"139e8687-3b74-4c66-8812-9204ad0a1e27"}';

do $test$
begin
  if public.is_gm() is distinct from true
     or (select count(*) from public.pois) <> 3
     or (select count(*) from public.poi_private) <> 2 then
    raise exception 'ECHEC : droits MJ';
  end if;
  update public.pois set status = 'published' where name = '__test_secret';
  if not found then
    raise exception 'ECHEC : publication par MJ';
  end if;
  update public.poi_private set notes = '__test_notes_modifiees'
    where poi_id = '00000000-0000-4000-8000-000000000001';
  if not found then
    raise exception 'ECHEC : écriture notes MJ';
  end if;
  update public.neighborhoods set description = '__test_autorise' where code = 'downtown-core';
  if not found then
    raise exception 'ECHEC : édition quartier par MJ';
  end if;
  insert into public.pois (name, category_code, latitude, longitude)
  values ('__test_creation_mj', 'other', 47.60, -122.33);
  if not exists (select 1 from public.pois
    where name = '__test_creation_mj' and status = 'classified') then
    raise exception 'ECHEC : statut confidentiel par défaut';
  end if;
  delete from public.pois where name = '__test_creation_mj';
  if not found then
    raise exception 'ECHEC : gestion POI par MJ';
  end if;
end;
$test$;

-- Vérifie que le changement de statut révèle le POI, pas les notes.
reset role;
set local role anon;
set local "request.jwt.claim.sub" = '';
set local "request.jwt.claims" = '{"role":"anon"}';
do $test$
begin
  if (select count(*) from public.pois) <> 2
     or not exists (select 1 from public.pois where name = '__test_secret')
     or has_table_privilege(current_user, 'public.poi_private', 'SELECT') then
    raise exception 'ECHEC : publication confidentielle';
  end if;
end;
$test$;

reset role;
rollback to savepoint emerald_test;
release savepoint emerald_test;

-- 6. Aucun POI fictif ne doit subsister, les liens Discord restent à renseigner.
do $test$
begin
  if (select count(*) from public.districts) <> 12
     or (select count(*) from public.neighborhoods) <> 34
     or (select count(*) from emerald_private.gm_users) <> 1
     or exists (select 1 from public.pois)
     or exists (select 1 from public.poi_private) then
    raise exception 'ECHEC : contrôle final';
  end if;
end;
$test$;

commit;

select 'EMERALD CITY : INSTALLATION ET TESTS OK' as resultat,
  (select count(*) from public.districts) as districts,
  (select count(*) from public.neighborhoods) as quartiers,
  (select count(*) from public.poi_categories) as categories,
  (select count(*) from public.pois) as poi;
