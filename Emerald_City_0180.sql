-- Emerald City 0.18.0 • Ork Underground • après la 0.17.3
-- Fichier privé MJ. Fermer les sessions d’édition avant de lancer le script entier.
-- Les noms des traverses et les tracés sont des propositions de campagne.
-- Les cinq repères sans ancrage utilisable restent dans le répertoire MJ.
-- Aucun changement des droits ni des buckets. Réexécution sans écrasement.
begin;
set local lock_timeout='8s';
do $guard$
begin
 if to_regprocedure('public.ec_model_173()') is null
 or to_regprocedure('public.ec_badge_172(text)') is null
 or not exists(select from storage.buckets where id='ec-poi-173' and not public)
 or not exists(select from emerald_private.gm_users)
 or (select count(*) from pg_class where oid in ('public.pois'::regclass,'public.poi_private'::regclass,
 'storage.objects'::regclass,'public.ec_episode_pois'::regclass) and relrowsecurity)<>4
 then raise exception 'Vérifier la base Emerald City 0.17.3, le bucket privé et les politiques de sécurité.'; end if;
end $guard$;
lock table public.pois,public.poi_private,public.ec_episode_pois in share row exclusive mode;
create table if not exists emerald_private.ou_import_180 (
 id uuid primary key, operation text not null, avant jsonb, apres jsonb, date_import timestamptz not null default now()
);
revoke all on emerald_private.ou_import_180 from public,anon,authenticated;
do $import$
declare
 sep constant text:=E'\n\n[Emerald City · POI 2075]\n';
 original constant uuid:='dc55dff5-2137-49ab-b680-356a3be39e6a';
 ancien public.pois; parent public.pois; nouveau public.pois; r record; j jsonb;
 body_text text; x double precision; y double precision; visibility text; msg text;
begin
 if exists(select from emerald_private.ou_import_180 where operation='terminé') then
   raise notice '0.18.0 déjà importée. Aucun changement.'; return;
 end if;
 select p.* into ancien from public.pois p
 where p.id=original or (public.ec_badge_172(p.description)->>'icon'='residence'
 and (public.ec_badge_172(p.description)->>'resident'='naphria' or
 (public.ec_badge_172(p.description)->>'resident' is null and p.name ilike '%naphria%'
 and (public.ec_badge_172(p.description)->'players') ? 'naphria')))
 order by (p.id=original) desc limit 1;
 if found then
   j:=public.ec_badge_172(ancien.description);
   if j is null or (j->>'icon') is distinct from 'residence'
     or not coalesce((j->'players') ? 'naphria',false) or coalesce(j->>'resident','naphria')<>'naphria'
     or (ancien.district_code is distinct from 'tacoma' and not (abs(ancien.latitude-47.166)<0.02 and abs(ancien.longitude+122.506)<0.04))
     or j ? 'plane' then
     raise exception 'Résidence de Naphria différente de celle de Lakewood. Aucune modification appliquée.';
   end if;
   body_text:=left(ancien.description,length(ancien.description)-strpos(reverse(ancien.description),reverse(sep))-length(sep)+1);
   j:=(j-array['players','resident','lifestyle','provisional'])||jsonb_build_object('layer','campaign','icon','building');
   update public.pois set name='Ancien domicile de Naphria',category_code='building',
      description=body_text||sep||j::text where id=ancien.id returning * into nouveau;
   insert into emerald_private.ou_import_180(id,operation,avant,apres) values(ancien.id,'Lakewood',to_jsonb(ancien),to_jsonb(nouveau));
 end if;
 if exists(select from public.pois p where public.ec_badge_172(p.description)->>'icon'='residence'
 and (public.ec_badge_172(p.description)->>'resident'='naphria' or
 (p.name ilike '%naphria%' and public.ec_badge_172(p.description)->'players' ? 'naphria'))) then
   raise exception 'Autre résidence de Naphria détectée. Import annulé.';
 end if;
 for r in select * from jsonb_to_recordset($data$
[
 {
  "id": "4e29d5c5-af24-5388-b917-9a91ac87c687",
  "name": "Accès du Big Rhino",
  "district": "downtown",
  "lng": -122.3368,
  "lat": 47.6058,
  "status": "published",
  "flags": {
   "plane": "gate",
   "ouZone": "market",
   "icon": "transport",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-rhino",
   "gateAt": "5756597b-57cb-5346-b288-880594623be3"
  },
  "body": "Un escalier à l’arrière du restaurant descend jusqu’aux premières échoppes du Bazaar.",
  "notes": "OU 2075 · Accès documenté, repère de surface existant. Restaurant. Escalier à l’arrière vers la Tourist Highway. Horaires de mission seulement.  S72 43, 46 • M0 13–14 • ES 85"
 },
 {
  "id": "2f062ce1-e233-513a-937b-481757b660b1",
  "name": "Lordstrung’s · accès du grand magasin",
  "district": "downtown",
  "lng": -122.3312,
  "lat": 47.609,
  "status": "published",
  "flags": {
   "plane": "gate",
   "ouZone": "mall",
   "icon": "transport",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-lord"
  },
  "body": "Au sous-sol, les panneaux du grand magasin cèdent la place aux enseignes de la Tourist Highway. Les résidents prennent la traverse à l’est.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Accès principal de la Tourist Highway. Ne pas reprendre la succursale de Parkland Mall.  S72 43, 113 • M0 13–14, PDF 28 • SW 44–45 • ES 85"
 },
 {
  "id": "faf88836-d616-5b3a-b321-3b2440744c00",
  "name": "Accès du Sheraton Tacoma",
  "district": "tacoma",
  "lng": -122.44,
  "lat": 47.2508,
  "status": "published",
  "flags": {
   "plane": "gate",
   "ouZone": "bay",
   "icon": "transport",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-hotel",
   "gateAt": "c6783cf6-8094-5a86-b341-28abf548363c"
  },
  "body": "L’entrée se trouve au sous-sol de l’hôtel. Les habitués évitent de traverser le hall au retour.",
  "notes": "OU 2075 · Accès documenté, repère de surface existant. Entrée au sous-sol. Les habitués évitent de ressortir par l’hôtel, par courtoisie.  S72 78–79"
 },
 {
  "id": "d7af2cdf-7bf0-5c83-81c3-8259787f0da7",
  "name": "Passage du Gravity Bar",
  "district": "downtown",
  "lng": -122.342,
  "lat": 47.611,
  "status": "classified",
  "flags": {
   "plane": "gate",
   "ouZone": "",
   "icon": "transport",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-gravity",
   "branch": [
    [
     -122.337,
     47.607
    ],
    [
     -122.3383,
     47.6082
    ],
    [
     -122.3409,
     47.6089
    ]
   ],
   "gateAt": "aff37304-81fa-55ec-a14c-bd7bc15e1394"
  },
  "body": "Une trappe verrouillée au sous-sol ouvre sur une galerie de maintenance.",
  "notes": "OU 2075 · Accès documenté, repère de surface existant. Trappe verrouillée au sous-sol. Établissement distinct du Gravity Bar North d’Everett.  S72 51–52, 86 • M1 13–14, PDF 29"
 },
 {
  "id": "3d8c1218-ee5b-53a0-af51-bd940011bc2d",
  "name": "Passage de Murphy’s Law",
  "district": "downtown",
  "lng": -122.35,
  "lat": 47.6159,
  "status": "classified",
  "flags": {
   "plane": "gate",
   "ouZone": "",
   "icon": "transport",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-murphy",
   "branch": [
    [
     -122.337,
     47.607
    ],
    [
     -122.3418,
     47.6101
    ],
    [
     -122.344,
     47.6131
    ],
    [
     -122.348,
     47.6149
    ]
   ],
   "gateAt": "f2ee7f22-f483-5741-b9a8-534fad25498a"
  },
  "body": "Le passage de la chambre froide dessert les galeries du front de mer.",
  "notes": "OU 2075 · Accès documenté, repère de surface existant. Trappe dans la chambre froide vers les environs de Pirate’s Cove. Ne prouve pas une sortie directe sur le quai.  S72 58 • M1 12"
 },
 {
  "id": "bacd165b-4b49-50ff-bc97-29b81ee4a0d0",
  "name": "Passage du Crying Wall",
  "district": "tacoma",
  "lng": -122.424,
  "lat": 47.253,
  "status": "classified",
  "flags": {
   "plane": "gate",
   "ouZone": "bay",
   "icon": "transport",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-wall",
   "branch": [
    [
     -122.4277,
     47.253
    ],
    [
     -122.4259,
     47.2525
    ]
   ],
   "gateAt": "d62e9308-78ba-5a0e-a036-750ce978a098"
  },
  "body": "Une ouverture surveillée dans les fondations du Bickson Building donne sur les galeries de Tacoma.",
  "notes": "OU 2075 · Accès documenté, repère de surface existant. Mémorial de 2039, passage dissimulé et surveillé. Information de Butch.  S72 75, 183"
 },
 {
  "id": "579db1e4-bc04-556e-8689-26fc05d7e261",
  "name": "698 Alaskan Way S · rampe de transit",
  "district": "downtown",
  "lng": -122.3356,
  "lat": 47.5965,
  "status": "standby",
  "flags": {
   "plane": "gate",
   "ouZone": "south",
   "icon": "warehouse",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-docks",
   "branch": [
    [
     -122.332,
     47.6004
    ],
    [
     -122.3336,
     47.5989
    ],
    [
     -122.3356,
     47.5984
    ]
   ]
  },
  "body": "Une large rampe descend sous le quai. Les anciens marquages réservent la voie centrale aux chariots de fret.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Rampe et transbordement. Dernier état connu lié à la reconstruction de la Tourist Highway. Disponibilité en 2075 à choisir.  M1 18–19"
 },
 {
  "id": "a671d22b-be2f-5180-807d-a4b0ebe4bd58",
  "name": "Tourist Highway",
  "district": "downtown",
  "lng": -122.3336,
  "lat": 47.608,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "mall",
   "icon": "landmark",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-highway"
  },
  "body": "Les enseignes se superposent au-dessus du passage entre le Big Rhino et Lordstrung’s. Des guides attendent les visiteurs aux deux extrémités.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Tracé, longueur au sol et niveaux exacts inconnus. Le plan de M0 couvre une portion.  M0 13–14, PDF 28 • M1 16 • M5 5–7 • ES 85"
 },
 {
  "id": "3d8acd21-863d-523e-89c2-9056f699e8ec",
  "name": "Bazaar",
  "district": "downtown",
  "lng": -122.337,
  "lat": 47.607,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "market",
   "icon": "shop",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-bazaar"
  },
  "body": "Les artisans travaillent derrière leurs comptoirs. Ici, on peut faire reprendre un manteau à sa taille et récupérer la commande en remontant.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Artisanat, vêtements et produits métahumains. Pas de frontière connue.  S72 43 • SW 42"
 },
 {
  "id": "8dcaa6e3-775e-5ffd-93fc-c9fcb9ae687c",
  "name": "Memorial Wall",
  "district": "downtown",
  "lng": -122.3343,
  "lat": 47.6071,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "mall",
   "icon": "landmark",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-memorial"
  },
  "body": "Les noms des victimes de l’incendie de 2072 couvrent une portion du mur. Des lampes restent allumées au pied des plaques.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Hommages aux victimes de l’incendie de 2072. À distinguer du Crying Wall de Tacoma.  M1 16 • M0 13–14"
 },
 {
  "id": "b99afad4-3801-5d36-9b2d-fd2ad1b6e124",
  "name": "Tusk",
  "district": "downtown",
  "lng": -122.3324,
  "lat": 47.6083,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "mall",
   "icon": "shop",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-tusk"
  },
  "body": "Vestes, protections et vêtements de travail pour grands gabarits. Les retouches se font au fond de la boutique.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Boutique de vêtements et de protections pour grands gabarits. Présence en 2075 à confirmer.  S72 43"
 },
 {
  "id": "25f60c4b-104e-5e4f-ba82-92229b1282be",
  "name": "Ancien Gold Mine",
  "district": "downtown",
  "lng": -122.3358,
  "lat": 47.6057,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "market",
   "icon": "bar",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-gold"
  },
  "body": "Il reste de l’ancien club une façade condamnée et quelques lettres de son enseigne.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Club puis cible d’une explosion. Aucune réouverture établie ici.  M1 16 • M5 5–7"
 },
 {
  "id": "f680f570-d8a6-5397-9cc8-653cf44cf818",
  "name": "Beans Outta’ Bulldog",
  "district": "downtown",
  "lng": -122.332,
  "lat": 47.6093,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "mall",
   "icon": "cafe",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-beans"
  },
  "body": "Le comptoir du café occupe le flanc d’un vieux véhicule. Deux tabourets font face à la machine.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Café aménagé dans un véhicule. Position et survie à confirmer.  SW 44–45, scène 2"
 },
 {
  "id": "8f481b39-9410-597d-b3bb-4d71fa902254",
  "name": "The Biz",
  "district": "downtown",
  "lng": -122.3333,
  "lat": 47.6072,
  "status": "classified",
  "flags": {
   "plane": "below",
   "ouZone": "mall",
   "icon": "shop",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-biz"
  },
  "body": "À la jonction des galeries, les étals se disputent chaque mètre de façade.",
  "notes": "OU 2075 · Source postérieure à 2075, emploi à arbitrer. À dater avant emploi en 2075. Identité avec le Bazaar ou le Goblin Market non établie.  ES 85"
 },
 {
  "id": "03d90b64-a90e-5b34-bde4-c3fc556c1c5d",
  "name": "Goblin Market · halte mobile",
  "district": "downtown",
  "lng": -122.3331,
  "lat": 47.6092,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "mall",
   "icon": "shop",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-market"
  },
  "body": "Les vendeurs montent leurs étals en quelques minutes. Au prochain passage, le marché aura peut-être changé de galerie.",
  "notes": "OU 2075 · Lieu documenté, position proposée. L’emplacement appartient à une scène. Garder l’identité du marché distincte de chaque installation.  S72 43 • M1 19–20, PDF 30 • SW 42"
 },
 {
  "id": "c3186b00-f4f9-557c-b676-38359faafd47",
  "name": "Cour des Traverses",
  "district": "downtown",
  "lng": -122.3296,
  "lat": 47.6097,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "works",
   "icon": "building",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-residents"
  },
  "body": "Des portes de logements alternent avec des ateliers. À partir du portique, les livraisons se poursuivent à la main.",
  "notes": "OU 2075 · Quartier habité documenté, nom et position de campagne. Une position relative qui fournit un précédent pour le logement de Naphria. Aucune adresse précise.  SW 44–47, scènes 2 et 3"
 },
 {
  "id": "c12d36b5-9dbd-577c-adbc-0759372ffac7",
  "name": "Atelier de Naphria",
  "district": "downtown",
  "lng": -122.3275,
  "lat": 47.6104,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "works",
   "icon": "residence",
   "layer": "players",
   "visited": false,
   "known": false,
   "origin": "ou180-naphria",
   "resident": "naphria",
   "players": [
    "naphria"
   ],
   "lifestyle": "Moyen"
  },
  "body": "Dans la traverse, on reconnaît l’atelier au ronronnement de l’extracteur au-dessus de la porte grise. Des tiroirs étiquetés montent jusqu’au plafond. Deux tasses sèchent au-dessus du petit évier. Derrière une cloison coulissante, la lumière d’une lampe de chevet passe sous la porte.",
  "notes": "OU 2075 · Campagne. Proposition MJ séparée de la décision du joueur. Galerie habitée à l’écart du passage des livraisons.  MJ Naphria • S72 43 • C6 80"
 },
 {
  "id": "0fd6bac5-69ed-526d-9077-a421ec512a1f",
  "name": "Station de ventilation des Traverses",
  "district": "downtown",
  "lng": -122.3285,
  "lat": 47.611,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "works",
   "icon": "service",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-vent"
  },
  "body": "Un grondement sourd traverse les grilles. Le tableau de permanence indique à qui signaler une panne d’extraction.",
  "notes": "OU 2075 · Campagne.   "
 },
 {
  "id": "ae9998fc-c5fc-5640-929d-0d4fa140adfe",
  "name": "Dépôt de reconstruction",
  "district": "downtown",
  "lng": -122.3306,
  "lat": 47.6083,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "mall",
   "icon": "warehouse",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-store"
  },
  "body": "Des rails de manutention relient les anciens hangars du chantier à la galerie de service.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Petit dépôt desservi par les galeries de service. Usage actuel inconnu.  M1 18–19"
 },
 {
  "id": "fac81417-610f-516a-b544-8dc624c0d904",
  "name": "Quai des balances",
  "district": "downtown",
  "lng": -122.3293,
  "lat": 47.598,
  "status": "classified",
  "flags": {
   "plane": "below",
   "ouZone": "south",
   "icon": "warehouse",
   "layer": "campaign",
   "visited": false,
   "known": false,
   "origin": "ou180-relais"
  },
  "body": "Un ancien quai de pesée dessert plusieurs galeries de fret indépendantes.",
  "notes": "OU 2075 · Campagne. Séparer le point de remise du domicile et du site yakuza. Le 698 est une option.  MJ S01E05 • M1 18–19"
 },
 {
  "id": "2c8abf17-31ea-5894-af43-f978bc2ac184",
  "name": "Cache sous le marché",
  "district": "downtown",
  "lng": -122.3414,
  "lat": 47.6093,
  "status": "classified",
  "flags": {
   "plane": "below",
   "ouZone": "",
   "icon": "building",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-pike",
   "branch": [
    [
     -122.337,
     47.607
    ],
    [
     -122.339,
     47.6076
    ]
   ]
  },
  "body": "Un réduit sec se cache derrière une cloison de briques sous le marché.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Rapprochement plausible avec Pike Place Farmer’s Market. Aucune entrée publique déduite.  S72 41, 59"
 },
 {
  "id": "7ff9e005-2293-5a4d-a655-41f73e071218",
  "name": "Pirate’s Cove",
  "district": "downtown",
  "lng": -122.3487,
  "lat": 47.6136,
  "status": "classified",
  "flags": {
   "plane": "below",
   "ouZone": "",
   "icon": "transport",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-cove",
   "branch": [
    [
     -122.337,
     47.607
    ],
    [
     -122.3418,
     47.6101
    ],
    [
     -122.344,
     47.6131
    ],
    [
     -122.346,
     47.6124
    ]
   ]
  },
  "body": "Les pontons de la crique suivent les parois d’une caverne ouverte sur le Puget Sound.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Trajet souterrain possible avec guide. Aucune coordonnée fiable.  M0 17–19 • M1 12"
 },
 {
  "id": "480bb4b2-877e-5790-b9b2-79be5b71a3ae",
  "name": "Entrepôt de Captain Jack",
  "district": "downtown",
  "lng": -122.34945,
  "lat": 47.61395,
  "status": "classified",
  "flags": {
   "plane": "below",
   "ouZone": "",
   "icon": "warehouse",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-jack",
   "branch": [
    [
     -122.3487,
     47.6136
    ]
   ]
  },
  "body": "Un entrepôt sur deux niveaux ouvre sur les pontons de la crique.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Bâtiment à deux niveaux, distinct du 698 Alaskan Way S.  M0 18–19, 23, PDF 27"
 },
 {
  "id": "f0e7ff97-0157-53a1-a730-43e3cf59e1a3",
  "name": "The Narrows",
  "district": "downtown",
  "lng": -122.3188,
  "lat": 47.589,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "narrows",
   "icon": "landmark",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-narrows"
  },
  "body": "Sous North Beacon Hill, des passerelles enjambent les failles. Les galeries se resserrent au sud, du côté des abris.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Abris dans la partie sud. Ne pas dessiner le contour de tout le quartier de surface.  M1 19–20 • M5 8–9"
 },
 {
  "id": "f68652b8-b194-542c-a4c4-36d86ba8b6ff",
  "name": "St. Mary’s Shelter",
  "district": "downtown",
  "lng": -122.3174,
  "lat": 47.5827,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "narrows",
   "icon": "service",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-mary"
  },
  "body": "À l’entrée du refuge, une ardoise indique les places encore disponibles et l’heure de la prochaine distribution.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Refuge communautaire tenu par Grandma dans M1.  M1 19 • M5 scène 3"
 },
 {
  "id": "f27cff89-216e-596e-9715-e6a0c58c0bc5",
  "name": "Clinique du Dr What",
  "district": "downtown",
  "lng": -122.3183,
  "lat": 47.5818,
  "status": "classified",
  "flags": {
   "plane": "below",
   "ouZone": "narrows",
   "icon": "hospital",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-what"
  },
  "body": "La petite bâtisse de briques ne porte aucune enseigne. Les habitués patientent sur le banc qui longe le mur.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Petit bâtiment de brique sans enseigne. Identité avec la clinique de V6 inconnue.  M5 8–9"
 },
 {
  "id": "aebdf75c-f351-553c-98f1-e0aca7f97f1a",
  "name": "Ferme de Fungitek",
  "district": "downtown",
  "lng": -122.328,
  "lat": 47.5961,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "south",
   "icon": "lab",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-farm"
  },
  "body": "Des étagères de cultures expérimentales remplissent d’anciennes galeries à température constante.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Accord de culture expérimentale. Le siège à Snohomish ne situe pas la ferme.  S72 43 • RH 118"
 },
 {
  "id": "77b22ff3-b465-59b4-86fb-26f12edcb243",
  "name": "Répartiteur des conduites",
  "district": "downtown",
  "lng": -122.3341,
  "lat": 47.6031,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "south",
   "icon": "service",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-water"
  },
  "body": "Des vannes numérotées répartissent l’eau entre les logements et les ateliers. Une équipe de garde se relaie dans le local vitré.",
  "notes": "OU 2075 · Infrastructure évoquée, installation et position de campagne. Menace magique dans le récit des Turgan Magnu. Date inconnue.  V6 134"
 },
 {
  "id": "520ee8c2-4ed6-50ec-9008-efc07c9ee8cc",
  "name": "Halle de la baie",
  "district": "tacoma",
  "lng": -122.4352,
  "lat": 47.2523,
  "status": "published",
  "flags": {
   "plane": "below",
   "ouZone": "bay",
   "icon": "shop",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-tac"
  },
  "body": "Les équipes du port passent y chercher un repas chaud avant de prendre leur service.",
  "notes": "OU 2075 · Campagne.   "
 },
 {
  "id": "417462f2-4342-5718-92ac-a4e4cae0c31a",
  "name": "Communauté des galeries est",
  "district": "redmond",
  "lng": -122.122,
  "lat": 47.672,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "redmond",
   "icon": "building",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-redmond"
  },
  "body": "Un collectif d’habitants entretient les pompes et les dortoirs des anciennes galeries.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Aucune connexion établie avec St. Jude’s. La trappe de S01E03 est une fausse piste.  SW 42 • E03 5, 10"
 },
 {
  "id": "56c3878d-5439-56dd-8a16-335c9811f47c",
  "name": "Voûtes du nord",
  "district": "everett",
  "lng": -122.205,
  "lat": 47.973,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "everett",
   "icon": "building",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-everett"
  },
  "body": "Les habitations sont regroupées autour d’une salle commune sous les charpentes métalliques.",
  "notes": "OU 2075 · Lieu documenté, position proposée. L’existence d’habitants ne suffit pas à attribuer un passage au Gravity Bar North.  RH PDF 109–110 • S72 86"
 },
 {
  "id": "6b76707d-ea4b-56f7-b56d-b1be864f9d30",
  "name": "Cour des fonderies",
  "district": "auburn",
  "lng": -122.228,
  "lat": 47.309,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "auburn",
   "icon": "building",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-auburn"
  },
  "body": "Les familles se partagent les fours, les outils et le monte-charge de la cour.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Pas de terminus ni de temps de trajet vérifié.  SW 42"
 },
 {
  "id": "ca953d66-cf83-5507-94f6-ba1eeb0e71be",
  "name": "Habitats des tubes de lave",
  "district": "puyallup",
  "lng": -122.283,
  "lat": 47.19,
  "status": "standby",
  "flags": {
   "plane": "below",
   "ouZone": "lava",
   "icon": "building",
   "layer": "general",
   "visited": false,
   "known": false,
   "origin": "ou180-puyallup"
  },
  "body": "Des cloisons légères découpent les tubes de roche noire en petites unités de vie.",
  "notes": "OU 2075 · Lieu documenté, position proposée. Éviter de prolonger les trottoirs historiques de Downtown jusque-là.  RH PDF 109–110 • SW 42"
 }
]
$data$::jsonb) d(id uuid,name text,district text,lng float8,lat float8,status text,flags jsonb,body text,notes text)
 loop
   if exists(select from public.pois p where p.id=r.id or lower(btrim(p.name))=lower(r.name)
        or public.ec_badge_172(p.description)->>'origin'=r.flags->>'origin')
   then raise exception 'Doublon potentiel pour %. Import annulé, vérifier le registre.',r.name; end if;
   x:=r.lng;y:=r.lat;visibility:=r.status;msg:=r.notes;
   if r.flags->>'resident'='naphria' then
      visibility:=coalesce(ancien.status,'standby');
      msg:=msg||' Les Traverses, côté Lordstrung’s. Le fourgon reste au quai. Seuls les chariots passent le seuil.';
   end if;
   if r.flags ? 'gateAt' then
     select p.* into parent from public.pois p where p.id=(r.flags->>'gateAt')::uuid and p.district_code=r.district
      and abs(p.latitude-y)<0.015 and abs(p.longitude-x)<0.025;
     if found then
       x:=parent.longitude;y:=parent.latitude;
       if parent.status<>'published' then visibility:='classified';end if;
     else
       visibility:='classified';msg:=msg||' Hôte de surface à vérifier avant toute révélation.';
       r.flags:=r.flags-'gateAt';
     end if;
   end if;
   insert into public.pois(id,name,category_code,district_code,latitude,longitude,status,description)
   values(r.id,r.name,coalesce((select code from public.poi_categories where code=r.flags->>'icon'),'service'),r.district,y,x,visibility,r.body||sep||r.flags::text)
   returning * into nouveau;
   insert into public.poi_private(poi_id,notes) values(r.id,msg);
   insert into emerald_private.ou_import_180(id,operation,apres) values(r.id,'création',to_jsonb(nouveau));
 end loop;
 if (select count(*) from emerald_private.ou_import_180 where operation='création')<>33
    or (select count(*) from public.pois where public.ec_badge_172(description)->>'resident'='naphria'
        and public.ec_badge_172(description)->>'icon'='residence')<>1
 then raise exception 'Import incomplet. Transaction annulée.'; end if;
 insert into emerald_private.ou_import_180(id,operation) values(gen_random_uuid(),'terminé');
end $import$;
set local role anon;
do $check$
begin
 if has_table_privilege(current_user,'public.poi_private','select')
 or exists(select from public.pois where status<>'published')
 or exists(select from storage.objects where bucket_id='ec-poi-173' and not public.ec_art_visible_173(name))
 then raise exception 'Échec du contrôle de la vue joueur. Transaction annulée.';end if;
end $check$;
reset role;
select count(*) filter(where h.operation='Lakewood') as ancien_domicile_conserve,
 count(*) filter(where h.operation='création') as nouveaux_poi,
 count(*) filter(where h.operation='création' and p.status='published') as publics,
 count(*) filter(where h.operation='création' and p.status='standby') as standby,
 count(*) filter(where h.operation='création' and p.status='classified') as mj_seul
from emerald_private.ou_import_180 h left join public.pois p using(id);
commit;
-- FIN 0.18.0
