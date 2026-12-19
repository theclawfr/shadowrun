-- Emerald City 0.15.0 · Migration des POI de la version 0.14.2
-- Dans le SQL Editor Supabase du projet Emerald City, exécuter tout ce fichier en une fois.
-- Fermer les onglets MJ avant de commencer. Relancer la carte une fois le bilan affiché.
-- Aucune modification des droits ni des fiches de POI déjà enregistrées.
-- La sauvegarde reste dans le schéma privé ec_poi_015. Ne pas l'exposer via la Data API.
begin;
set local lock_timeout = '6s';
set local statement_timeout = '45s';
lock table public.districts, public.pois, public.poi_private in share row exclusive mode;
lock table public.poi_categories, public.neighborhoods, emerald_private.gm_users in share mode;

do $guard$
begin
  if to_regnamespace('ec_poi_015') is not null then
    raise exception 'Sauvegarde 0.15 déjà présente. Aucun nouvel import.';
  end if;
  if not exists (select from emerald_private.gm_users)
    or (select count(*) from pg_class where oid in ('public.pois'::regclass,'public.poi_private'::regclass) and relrowsecurity) <> 2
    or exists (select from public.districts where description like '%"_ecPoiSource"%')
    or not exists (select from public.districts where code='downtown') then
    raise exception 'Vérifier le projet, les droits MJ, la RLS et la version de la base.';
  end if;
end $guard$;

-- Sauvegarde transactionnelle des tables de contenu, avant toute écriture dans public.
create schema ec_poi_015;
revoke all on schema ec_poi_015 from public, anon, authenticated, service_role;
create table ec_poi_015.pois as table public.pois;
create table ec_poi_015.poi_private as table public.poi_private;
create table ec_poi_015.districts as table public.districts;
create table ec_poi_015.neighborhoods as table public.neighborhoods;
create table ec_poi_015.poi_categories as table public.poi_categories;
create table ec_poi_015.journal (
  origin text primary key, owner_code text not null, action text not null,
  poi_id uuid, after_row jsonb, migrated_at timestamptz not null default now()
);
create table ec_poi_015.zone (
  code text primary key, separator text not null, body text not null,
  fields jsonb not null, after_text text
);
revoke all on all tables in schema ec_poi_015 from public, anon, authenticated, service_role;

create temporary table ec_inputs (
  origin text primary key, uid uuid not null unique, owner_code text not null,
  title text not null, keys text[] not null, icon text not null, district text not null,
  area text, lat float8, lng float8, address text, body text,
  guide_page text, visited boolean, known boolean
) on commit drop;

insert into ec_inputs values
('canon-tac-1','bec9d980-bdba-5b77-869c-cd4591b3f534','tacoma','Basil’s Faulty Bar',array['basilsfaultybar'],'bar','tacoma','tac-menlo-park',47.2703,-122.5165,'Westgate Boulevard & Pearl Street','Petit bar de quartier de Westgate.','74',false,false),
('canon-tac-2','f7b8e5ac-8a3a-5763-ab91-abfa8421df26','tacoma','Brichert Paper Mills',array['brichertpapermills'],'corporation','tacoma','tac-northeast-tacoma',47.285,-122.373,'31st Street NE & 53rd Avenue NE','Papeterie historique qui fabrique aussi des papiers techniques.','74',false,false),
('canon-tac-3','03df8a0e-9371-5075-aba3-6762b15e691e','tacoma','The Cathode Glow',array['cathodeglow'],'bar','tacoma','tac-north-end',47.2554,-122.477,'Sixth Avenue & N. Cedar Street','Les ordinateurs de collection du bar fonctionnent encore. On y dispute des tournois de jeux rétro.','74',false,false),
('canon-tac-4','60a5afc8-4d6c-589d-8921-24e73bd625e7','tacoma','Charles Royer Station',array['charlesroyerstation'],'service','tacoma','tac-tacoma-center',47.2396,-122.4268,'1001 Puyallup Avenue','Grande gare du métroplex, avec correspondances pour les lignes régionales.','74',false,false),
('canon-tac-5','d62e9308-78ba-5a0e-a036-750ce978a098','tacoma','The Crying Wall',array['cryingwall'],'landmark','tacoma','tac-port-of-tacoma',47.253,-122.424,'Bickson Building · E. 11th Street & St. Paul Avenue','Mémorial souterrain dédié aux victimes métahumaines de la Nuit de la Rage.','75',false,false),
('canon-tac-6','0ec995d3-2ddf-5c73-8264-91b6ea701079','tacoma','DeClerry’s',array['declerrys'],'bar','tacoma','tac-northeast-tacoma',47.293,-122.413,'15th Avenue NE & 38th Street NE','Bar ouvrier des hauteurs de Tacoma.','75',false,false),
('canon-tac-7','a8cf174c-54cb-5d59-b533-7e139a983fe3','tacoma','Doctors Hospital of Tacoma',array['doctorshospitaloftacoma'],'hospital','tacoma','tac-tacoma-center',47.2556,-122.445,'737 S. Fawcett Avenue','Centre orthopédique réputé pour ses consultations gratuites.','75',false,false),
('canon-tac-8','f180c9c1-242a-5acd-bd1b-09d6569132e3','tacoma','Federated-Boeing Metalworks',array['federatedboeingmetalworks'],'corporation','tacoma','tac-port-of-tacoma',47.246,-122.394,'Port of Tacoma Road & Marshall Avenue','Site métallurgique de Federated-Boeing dans la zone portuaire.','75',false,false),
('canon-tac-9','c0bb88cf-28d6-5416-8dbd-3c33bac8f49a','tacoma','Fenris Nacht',array['fenrisnacht'],'bar','tacoma','tac-northeast-tacoma',47.273,-122.378,'1807 49th Avenue Court NE','Bar au fond d’une impasse dans une ancienne zone résidentielle.','75',false,false),
('canon-tac-10','5904f37a-8419-5bf3-a66c-6db00b2c2982','tacoma','Gianelli’s Restaurant',array['gianellisrestaurant'],'bar','tacoma','tac-northeast-tacoma',47.296,-122.411,'15th Avenue NE & 42nd Street NE','Restaurant italien familial de Northeast Tacoma.','76',false,false),
('canon-tac-11','8cc8f377-189c-57f4-922f-4f9dd56b2245','tacoma','Humana Hospital',array['humanahospital'],'hospital','tacoma','tac-sixth-avenue',47.243,-122.474,'S. 19th Street & S. Lawrence Street','Grand hôpital bénéficiant du soutien financier de Shiawase.','76',false,false),
('canon-tac-12','9fa111a0-7d5e-5905-98db-300b890626ac','tacoma','Lakewood Comfy Cubicle',array['lakewoodcomfycubicle'],'building','tacoma','tac-lakewood-center',47.1638,-122.519,'6125 Motor Avenue SW','Hôtel capsule bon marché de Lakewood.','76',false,false),
('canon-tac-13','9834a2e8-a85c-5943-84ef-76b776dd3a8d','tacoma','Lakewood Shezan',array['lakewoodshezan'],'bar','tacoma','tac-lakewood-center',47.1547,-122.5198,'Gravelly Lake Drive & 112th Street SW','La carte associe les cuisines de Tanzanie et d’Inde.','76',false,false),
('canon-tac-14','c5433457-94ae-5456-9b25-a000cddc4cea','tacoma','Learson Shipyards',array['learsonshipyards'],'corporation','tacoma','tac-port-of-tacoma',47.258,-122.401,'E. 11th Street & Maine View Drive','Chantiers navals qui construisent aussi bien de petites unités que des superpétroliers.','76',false,false),
('canon-tac-15','4f4ea3fa-3e04-5811-bc61-a330461c0176','tacoma','Margaret Bridge Child Health Hospital',array['margaretbridgechildhealthhospital'],'hospital','tacoma','tac-tacoma-center',47.2604,-122.4525,'315 South K Street','Hôpital pédiatrique connu pour ses recherches sur les maladies infantiles chez les métahumains.','77',false,false),
('canon-tac-16','9526ae96-901f-5ba3-8357-0fc0eca7a9c9','tacoma','Olga’s Tearoom',array['olgastearoom'],'bar','tacoma','tac-federal-way',47.357,-122.288,'Old Military Road','Salon de thé russe dans une ancienne maison de ville. Spécialités d’Europe de l’Est.','77',false,false),
('canon-tac-17','07066b3b-16cc-5315-9460-1bcd2d48ab7e','tacoma','PacRim Communications Unlimited',array['pacrimcommunicationsunlimited'],'corporation','tacoma','tac-north-end',47.2551,-122.483,'Sixth Avenue & Union Avenue','Opérateur de télécommunications actif à Seattle et dans le Conseil Salish-Shidhe.','78',false,false),
('canon-tac-18','3407aa05-2d10-5cf4-bf5c-c2fb8a212eff','tacoma','Palace of China',array['palaceofchina'],'bar','tacoma','tac-university-place',47.211,-122.546,'Soundview Drive W. & Brookside Way','Club au décor de Chine médiévale proposant des spectacles d’illusions magiques.','78',false,false),
('canon-tac-19','07248727-cde7-51cd-9e7d-8c151ff6c4ee','tacoma','Peaceable Kingdom',array['peaceablekingdom'],'bar','tacoma','tac-south-tacoma',47.224,-122.439,'Tacoma Avenue & S. 37th Street','Restaurant de cuisine sino-américaine et thaïlandaise.','78',false,false),
('canon-tac-20','08b72fe1-221e-59ed-aab6-e60c500258cf','tacoma','Port of Tacoma Police Station',array['portoftacomapolicestation'],'police','tacoma','tac-tacoma-center',47.245,-122.4295,'25 E. 18th Street & D Street East','Poste de Knight Errant desservant le secteur du port.','78',false,false),
('canon-tac-21','fa14a3e3-61fe-5362-9645-e1baa4b28faf','tacoma','Sea-Tac Mall',array['seatacmall'],'building','tacoma','tac-federal-way',47.314,-122.308,'S. 320th Street & Pacific Highway','Le plus vaste centre commercial du district, à Federal Way.','78',false,false),
('canon-tac-22','c6783cf6-8094-5a86-b341-28abf548363c','tacoma','Sheraton Tacoma',array['sheratontacoma'],'building','tacoma','tac-tacoma-center',47.2508,-122.44,'S. 13th Street & Broadway Plaza','Hôtel au décor du début du siècle. Des métahumains y ont trouvé refuge pendant la Nuit de la Rage.','78',false,false),
('canon-tac-23','26a4b8b1-462c-5f52-92ae-06af89e1180a','tacoma','Shiawase',array['shiawase'],'corporation','tacoma','tac-tacoma-center',47.256,-122.45,'Sixth Avenue S. & J Street','Les deux tours abritent le siège régional de Shiawase pour le Nord-Ouest Pacifique.','79',false,false),
('canon-tac-24','827d7ffa-64ba-50f9-8d31-e137890cb14f','tacoma','Silcox Island Correctional Facility',array['silcoxislandcorrectionalfacility'],'service','tacoma','tac-american-lake',47.12899,-122.56485,'Silcox Island · American Lake','Prison municipale de trente étages sur une île boisée d’American Lake.','79',false,false),
('canon-tac-25','eedd255c-8fd5-5435-b509-7636778d4067','tacoma','Tacoma Charity General',array['tacomacharitygeneral'],'hospital','tacoma','tac-tacoma-center',47.2604,-122.4514,'315 South K Street','Établissement caritatif qui accueille les patients sans assurance et les habitants démunis.','79',false,false),
('canon-tac-26','3199e19d-7bb6-5b15-80f7-5aeb1ec9bdf3','tacoma','Tacoma District Courthouse',array['tacomadistrictcourthouse'],'service','tacoma','tac-tacoma-center',47.253,-122.437,'1102 A Street','Tribunal du district, face aux bureaux de nombreux professionnels du droit.','80',false,false),
('canon-tac-27','14f8350a-bd60-558a-882f-c0e081dab627','tacoma','Tacoma District Hall',array['tacomadistricthall'],'service','tacoma','tac-tacoma-center',47.2561,-122.442,'747 Market Street','L’administration du district occupe quinze étages dans un bâtiment Art déco.','80',false,false),
('canon-tac-28','b1a041e5-c119-5e2b-8b81-09519c8bed78','tacoma','Tacoma Dome Hotel',array['tacomadomehotel'],'building','tacoma','tac-tacoma-center',47.238,-122.4273,'E. 26th Street & E Street','Hôtel haut de gamme aux chambres spacieuses près du Tacoma Dome.','80',false,false),
('canon-tac-29','b61325f2-10d8-5825-9253-6b34b53dc508','tacoma','Tacoma Ferry Terminal',array['tacomaferryterminal'],'service','tacoma','tac-north-end',47.2772,-122.473,'Oakes Street & N. 32nd Street','Embarcadère des ferries vers Downtown, Everett et les îles du Sound.','80',false,false),
('canon-tac-30','b62df7f3-634d-585f-a764-c711cdb10195','tacoma','Tacoma Mall',array['tacomamall'],'building','tacoma','tac-tacoma-mall',47.214,-122.473,'47th Street & Pine Street','Galeries marchandes anciennes, notamment connues pour leurs antiquaires.','80',false,false),
('canon-tac-31','2fb7b3f6-19ca-5fef-a72b-47889a55fef3','tacoma','Tacoma Nybbles & Bytes',array['tacomanybblesbytes'],'service','tacoma','tac-tacoma-mall',47.2205,-122.468,'4020 S. Steele Street','Équipement matriciel, talismans et ouvrages ésotériques réunis dans une même boutique.','80',false,false),
('canon-tac-32','95ea6a86-d70e-5a3b-8767-d3718d66d4f3','tacoma','Tacoma Purple Haze',array['tacomapurplehaze'],'bar','tacoma','tac-tacoma-center',47.2388,-122.443,'S. 25th Street & Jefferson Avenue','Cuisine du Texas, d’Aztlan et de la nation Pueblo.','80',false,false),
('canon-tac-33','3974086b-fe81-57ec-952b-a0c9bba0eae1','tacoma','Tacoma Style',array['tacomastyle'],'bar','tacoma','tac-university-place',47.192,-122.548,'Grandview Drive & Sunset Beach Road','Restaurant de cuisine salish avec piste de danse au niveau inférieur.','80',false,false),
('canon-tac-34','61e55732-d75f-5bb7-89a2-ca1da63fe64e','tacoma','Villa Plaza',array['villaplaza'],'building','tacoma','tac-lakewood-center',47.166,-122.512,'Gravelly Lake Drive & Alfaretta Street','Centre commercial sur deux niveaux mêlant galeries couvertes et boutiques en plein air.','80',false,false),
('canon-tac-35','6715a691-4978-55de-bd3b-3bd4195b1f04','tacoma','Zalensky’s Electronics',array['zalenskyselectronics'],'service','tacoma','tac-university-place',47.234,-122.537,'27th Street W. & Bridgeport Way','Boutique d’électronique sur Bridgeport Way.','80',false,false),
('canon-redmond-aces','529969bc-040a-55d6-baab-c357a5689df8','redmond','Aces',array['aces'],'bar','redmond','redmond-kingsgate',47.697,-122.15,'130th Avenue & 142nd Street','Bar de quartier connu pour ses soirées mouvementées.','118',false,false),
('canon-redmond-banshee','56671789-1dc7-5c50-9088-e0e6929d16c8','redmond','Banshee',array['banshee'],'bar','redmond','redmond-touristville',47.661,-122.128,'1267 163rd Avenue NE','Un comptoir sans prétention où boire au calme.','118',false,false),
('canon-redmond-the-body-mall','2b26c745-a0ff-5efa-a2e6-923affbaf53a','redmond','The Body Mall',array['bodymall'],'hospital','redmond','redmond-glow-city',47.592,-122.004,'Issaquah-Beaver Lake Road & East Beaver Lake Drive','Ancien hôpital reconverti en marché de soins et de prothèses.','118',false,false),
('canon-redmond-carnation-seattle-ranch','d3df328c-2bb7-5d35-9476-6fd49a7efdf7','redmond','Carnation-Seattle Ranch',array['carnationseattleranch'],'landmark','redmond','redmond-sophocles',47.664,-121.976,'3165 NE 60th Street','Exploitation proche de la frontière du Conseil Salish-Shidhe.','118',false,false),
('canon-redmond-crusher-495','849de023-9da5-564c-a701-a049b2ad95ac','redmond','Crusher 495',array['crusher495'],'bar','redmond','redmond-kingsgate',47.701,-122.155,'124th Avenue & 143rd Street','Club tenu par des orks depuis plus de trente ans.','119',false,false),
('canon-redmond-downfall','94574c16-6dfb-5a63-94c4-aaa629f9e882','redmond','Downfall',array['downfall'],'bar','redmond','redmond-woodinville',47.738,-122.143,'NE 175th Street & 140th Avenue NE','Bar de Woodinville apprécié pour la tenue de sa salle.','119',false,false),
('canon-redmond-dr-bob-s-quickstitch-clinic','b1c46aa1-cedc-53eb-b413-fd913347a2b9','redmond','Dr. Bob’s Quickstitch Clinic',array['drbobsquickstitchclinic'],'hospital','redmond','redmond-touristville',47.648,-122.133,'150th Avenue NE & NE 36th Street','Clinique de rue pour les urgences du quotidien.','119',false,false),
('canon-redmond-hollywood-correctional-facility','7814752b-358f-5cb4-95b8-f8e3982795cd','redmond','Hollywood Correctional Facility',array['hollywoodcorrectionalfacility'],'service','redmond','redmond-hollywood',47.706,-122.117,'156th Place NE & 159th Avenue NE','Principal établissement pénitentiaire de Redmond.','120',false,false),
('canon-redmond-hollywood-hospital','0f9b44de-c970-5c1d-9029-d0807c13bf9b','redmond','Hollywood Hospital',array['hollywoodhospital'],'hospital','redmond','redmond-hollywood',47.708,-122.127,'153rd Street & 154th Avenue','Hôpital de quartier aux moyens limités.','120',false,false),
('canon-redmond-hollywood-simsense-entertainments','1a8c68c5-ed93-52eb-9897-150f8b48f402','redmond','Hollywood Simsense Entertainments',array['hollywoodsimsenseentertainments'],'corporation','redmond','redmond-hollywood',47.698,-122.116,'NE 145th Street & 168th Avenue','Vente de matériel et de puces simsens à petit prix.','120',false,false),
('canon-redmond-the-jackal-s-lantern','3b1e194c-732d-5abd-987d-50e3f1150d34','redmond','The Jackal’s Lantern',array['jackalslantern'],'bar','redmond','redmond-bargain-basement',47.644,-122.118,'25th Street & 168th Avenue NE','Bar bon marché au mobilier de récupération.','120',false,false),
('canon-redmond-the-joke','e000a3bc-e5f7-5589-bda8-ba29db6a9a98','redmond','The Joke',array['joke'],'bar','redmond','redmond-bargain-basement',47.664,-122.06,'Union Hill Road & 208th Avenue NE','Club de nuit et salle de spectacles sur Union Hill Road.','120',false,false),
('canon-redmond-life-eez-appliances','b27a046c-5cb3-5101-93dd-7d4c1bd5b7e9','redmond','Life-Eez Appliances',array['lifeeezappliances'],'corporation','redmond','redmond-bargain-basement',47.654,-122.093,'West Morrison Street & Stewart Avenue','Fabrication d’appareils de cuisine et d’entretien.','120',false,false),
('canon-redmond-the-mad-woman','0b854acc-9497-51b3-9092-e47bfbf379dc','redmond','The Mad Woman',array['madwoman'],'bar','redmond','redmond-bargain-basement',47.649,-122.03,'51st Street NE & 228th Avenue NE','Discothèque à l’est du quartier résidentiel.','120',false,false),
('canon-redmond-monohan-vehicles','e70f423e-ada7-51f8-9da8-2e8baf436fa4','redmond','Monohan Vehicles',array['monohanvehicles'],'corporation','redmond','redmond-brain-heaven',47.575,-122.038,'Black Nugget Road','Usine de véhicules de police et de matériel roulant militaire.','121',false,false),
('canon-redmond-novelty-hill-sleep-eat','58a40a71-98c1-5cd2-8f7c-d0e19c1db0ed','redmond','Novelty Hill Sleep & Eat',array['noveltyhillsleepeat'],'building','redmond','redmond-sophocles',47.694,-121.982,'Novelty Hill Road & West Snoqualmie Valley Road','Hôtel capsule dans un ancien entrepôt.','121',false,false),
('canon-redmond-phoenix-house','bb24990c-4ce2-5fde-9d9f-3e8ef17c036b','redmond','Phoenix House',array['phoenixhouse'],'bar','redmond','redmond-sophocles',47.661,-122.018,'Union Hill Road','Restaurant japonais de Union Hill Road.','121',false,false),
('canon-redmond-redmond-center','3f0483b3-c5d1-5478-9db3-60dc80999fe0','redmond','Redmond Center',array['redmondcenter'],'building','redmond','redmond-touristville',47.673,-122.122,'Redmond Way & Avondale Way NE','Centre commercial de deux niveaux aux galeries vieillissantes.','121',false,false),
('canon-redmond-redmond-district-courthouse','89264af9-0589-57f6-874a-e2922328636e','redmond','Redmond District Courthouse',array['redmonddistrictcourthouse'],'service','redmond','redmond-touristville',47.678,-122.123,'NE 85th Street & 163rd Avenue','Tribunal du district de Redmond.','121',false,false),
('canon-redmond-redmond-district-hall','cf56989c-2be6-547e-af55-b53318950831','redmond','Redmond District Hall',array['redmonddistricthall'],'service','redmond','redmond-touristville',47.678,-122.133,'15670 NE 85th Street','Bureaux de l’administration du district.','121',false,false),
('canon-redmond-redmond-general','972adf5f-db74-5611-a2ce-ec311c064a8b','redmond','Redmond General',array['redmondgeneral'],'hospital','redmond','redmond-touristville',47.678,-122.121,'164th Avenue NE & NE 85th Street','Hôpital général proche du tribunal.','121',false,false),
('canon-redmond-the-skeleton','16d72de8-3014-5fd4-be94-65330e6d590d','redmond','The Skeleton',array['skeleton'],'bar','redmond','redmond-bargain-basement',47.651,-122.078,'Redmond Fall City Road & 196th Avenue NE','Club de rock historique des Barrens.','122',false,false),
('canon-redmond-squatters-mall','d68d8fb7-5efe-549f-b569-b1ccbfb236bd','redmond','Squatters’ Mall',array['squattersmall'],'building','redmond','redmond-glow-city',47.606,-122.014,'NE 8th Street & 244th Avenue NE','Ancien centre commercial occupé depuis le Crash de 2029.','122',false,false),
('canon-redmond-yoshiro-s','b34797c6-82e0-59c5-84e0-a9ef7306d8c2','redmond','Yoshiro’s',array['yoshiros'],'bar','redmond','redmond-woodinville',47.741,-122.138,'Woodinville Snohomish Road & 175th Street NE','Cantine japonaise spécialisée dans les plats à base de soja.','122',false,false),
('canon-puyallup-archie-s','1e1fa6c5-ec59-580c-bb24-ad76e6ae8a3f','puyallup','Archie’s',array['archies'],'service','puyallup','puyallup-loveland',47.14,-122.286,'8th Avenue E. & 10th Avenue E.','Boutique de farces, accessoires et gadgets de Loveland.','126',false,false),
('canon-puyallup-the-armadillo','0eabc43b-45c3-5837-bff9-1fc8d4eea761','puyallup','The Armadillo',array['armadillo'],'bar','puyallup','puyallup-loveland',47.143,-122.277,'128th Street E. & Intercity 161','Bar fréquenté par les passionnés d’informatique.','126',false,false),
('canon-puyallup-the-bishop-s-corpse','6342b172-0fe9-5558-8423-a227cff12c6d','puyallup','The Bishop’s Corpse',array['bishopscorpse'],'bar','puyallup','puyallup-lake-kapowsin',47.079,-122.197,'224th Street E. & Intercity 161','Petit restaurant familial sur la 161.','126',false,false),
('canon-puyallup-black-junk-yards','30f7a306-c5a4-52a8-a3c7-62de0de0c483','puyallup','Black Junk Yards',array['blackjunkyards'],'service','puyallup','puyallup-carbonado',47.158,-122.06,'Buckley Boulevard & 234th Avenue E.','Casse automobile où les carcasses s’empilent sur plusieurs niveaux.','126',false,false),
('canon-puyallup-the-crime-mall','bc925ccf-7528-5196-a998-46a4c8a50cc2','puyallup','The Crime Mall',array['crimemall'],'building','puyallup','puyallup-loveland',47.135,-122.242,'136th Street E. & 122nd Avenue E.','Marché informel installé dans un centre commercial de trois étages.','127',false,false),
('canon-puyallup-the-daisy-chain','2a221c9a-950d-5f09-a613-0c3b4c4374ac','puyallup','The Daisy Chain',array['daisychain'],'bar','puyallup','puyallup-tarislar',47.024,-122.206,'SE 400th Street & 196th Avenue SE','Bar à l’esthétique gothique elfique.','127',false,false),
('canon-puyallup-deireadh-an-tuartheil','f6d76743-0299-5fc5-ba5f-6278b99d2b74','puyallup','Deireadh An Tuartheil',array['deireadhantuartheil'],'hospital','puyallup','puyallup-tarislar',47.022,-122.238,'2278 East 408th Street East','Hôpital communautaire de Tarislar.','128',false,false),
('canon-puyallup-the-good-samaritan-hospital','a403118f-0a6b-50f5-bf91-ec8f53b6a268','puyallup','The Good Samaritan Hospital',array['goodsamaritanhospital'],'hospital','puyallup','puyallup-puyallup',47.179,-122.287,'407 14th Avenue SE','Hôpital qui accueille aussi les équipes médicales des UCAS en formation.','128',false,false),
('canon-puyallup-hell-s-kitchen-tours','def5584e-fd2f-5025-b3c0-1f6ec7e2737d','puyallup','Hell’s Kitchen Tours',array['hellskitchentours'],'service','puyallup','puyallup-hell-s-kitchen',47.193,-122.098,'214th Avenue E. & Old Summer Buckley Highway','Survols touristiques des champs de lave et des geysers.','128',false,false),
('canon-puyallup-howlin-good-time','7434d12e-c7e9-5e52-9f5e-e87a1a14dcc9','puyallup','Howlin’ Good Time',array['howlingoodtime'],'bar','puyallup','puyallup-hell-s-kitchen',47.173,-122.112,'108th Street E. & 202nd Avenue E.','Bar country et western.','129',false,false),
('canon-puyallup-kenston-aircraft-interiors','0fc67783-d5a6-5a56-958d-50d360f62561','puyallup','Kenston Aircraft Interiors',array['kenstonaircraftinteriors'],'corporation','puyallup','puyallup-loveland',47.116,-122.28,'176th Street E. & 38th Avenue E.','Fabrication d’aménagements de cabines pour avions de ligne.','129',false,false),
('canon-puyallup-loveland-bump-sleep','e639076c-586b-50d2-9f35-3593c51cbfac','puyallup','Loveland Bump & Sleep',array['lovelandbumpsleep'],'building','puyallup','puyallup-loveland',47.096,-122.289,'204th Street E. & 14th Avenue E.','Hébergement économique à Loveland.','129',false,false),
('canon-puyallup-loveland-quinn-s','ed21e2cc-921a-542d-b256-8683ccaa0183','puyallup','Loveland Quinn’s',array['lovelandquinns'],'bar','puyallup','puyallup-loveland',47.124,-122.292,'22nd Avenue E. & National Park Highway','Club de nuit fréquenté par les militaires en permission.','129',false,false),
('canon-puyallup-mcmillin-correctional-facilities','d9fb0cf7-a167-5c81-8ab8-0cf592f2c44c','puyallup','McMillin Correctional Facilities',array['mcmillincorrectionalfacilities'],'service','puyallup','puyallup-loveland',47.166,-122.232,'Pioneer Way & 128th Street E.','Établissement pénitentiaire de sécurité minimale.','129',false,false),
('canon-puyallup-petrowski-farms','2d0f13e6-ddb7-57b7-8726-6ca612982883','puyallup','Petrowski Farms',array['petrowskifarms'],'corporation','puyallup','puyallup-morgan-lake',47.112,-122.144,'22481 Country Drive E.','Exploitation agricole familiale depuis cinq générations.','129',false,false),
('canon-puyallup-puyallup-district-courthouse','54fb7ca9-154e-5b48-bb81-8dd2365227ef','puyallup','Puyallup District Courthouse',array['puyallupdistrictcourthouse'],'service','puyallup','puyallup-puyallup',47.181,-122.278,'10th Avenue SE & 13th Street SE','Tribunal du district.','130',false,false),
('canon-puyallup-puyallup-district-hall','90f99b6f-32f0-5ecc-9b88-4784be1c95bf','puyallup','Puyallup District Hall',array['puyallupdistricthall'],'service','puyallup','puyallup-puyallup',47.185,-122.278,'7th Avenue SE & 13th Street SE','Siège de l’administration de Puyallup.','130',false,false),
('canon-puyallup-puyallup-lodge','93101735-0449-54a9-ac89-06cbaacdc7ee','puyallup','Puyallup Lodge',array['puyalluplodge'],'building','puyallup','puyallup-puyallup',47.188,-122.271,'102nd Avenue E. & 104th Street E.','Hôtel capsule à petit prix.','130',false,false),
('canon-puyallup-the-spirit-focus','1d9172a3-1b2f-5d6c-8437-346209a4fb0c','puyallup','The Spirit Focus',array['spiritfocus'],'bar','puyallup','puyallup-loveland',47.092,-122.289,'Spanaway-McKenna Highway & 208th Street','Club de jazz apprécié de la communauté éveillée.','130',false,false),
('canon-puyallup-twenten-s','2058e969-cf77-5346-9c1d-95d0bbf7c588','puyallup','Twenten’s',array['twentens'],'bar','puyallup','puyallup-lake-kapowsin',47.068,-122.154,'Kapowsin Highway & Intercity 161','Restaurant spécialisé dans la haute cuisine à base de soja.','130',false,false),
('canon-puyallup-underworld-93','9088f8ab-195e-57bc-86e7-f06cbb5716c3','puyallup','Underworld 93',array['underworld93'],'bar','puyallup','puyallup-puyallup',47.218,-122.274,'4819 96th Avenue E.','Salle de concert de référence du métroplexe.','130',false,false),
('canon-bel-ares-macrotechnology','57f59cb7-11b8-5285-9943-0443d4e19b93','bellevue','Ares Macrotechnology',array['aresmacrotechnology'],'corporation','bellevue','bel-centre-de-bellevue',47.5956,-122.1968,'Bellevue Way SE & SE 16th Street','Le siège régional d’Ares domine le lac. On reconnaît de loin sa façade de marbre rouge et de verre cuivré.','67',false,false),
('canon-bel-bellevue-art-museum','5912f90f-29f6-5712-af06-ca5c2b28e4c2','bellevue','Bellevue Art Museum',array['bellevueartmuseum'],'landmark','bellevue','bel-vuecrest',47.6176,-122.2013,'NE 8th Street & Bellevue Way','Trois étages de collections et des visites commentées en réalité augmentée.','67',false,false),
('canon-bel-bellevue-correctional-facility','f17c3889-15db-5631-8efc-29aee8d6817f','bellevue','Bellevue Correctional Facility',array['bellevuecorrectionalfacility'],'security','bellevue','bel-newcastle',47.546,-122.151,'May Valley Road SE','Lone Star gère cet établissement pénitentiaire que les habitants surnomment The Brickyard.','67',false,false),
('canon-bel-bellevue-crab-house','4c1b97dd-1e95-55c5-8438-a310ef116b18','bellevue','Bellevue Crab House',array['bellevuecrabhouse'],'restaurant','bellevue','bel-centre-de-bellevue',47.6151,-122.196,'108th Avenue NE','Une table du quartier d’affaires réputée pour ses pattes de crabe de Dungeness.','67',false,false),
('canon-bel-bellevue-district-courthouse','4d9e4290-f0e7-56b4-af83-8789594e7ba0','bellevue','Bellevue District Courthouse',array['bellevuedistrictcourthouse'],'building','bellevue','bel-bellevue-square',47.61,-122.201,'Bellevue Way SE & Main Street','Au tribunal du district, les agents de Knight Errant croisent régulièrement ceux de la division pénitentiaire de Lone Star.','67',false,false),
('canon-bel-bellevue-district-hall','46f61d04-5220-5cdc-9012-d974b8ad5e25','bellevue','Bellevue District Hall',array['bellevuedistricthall'],'building','bellevue','bel-centre-de-bellevue',47.6099,-122.188,'1151 East Main Street','Le maire et les services administratifs de Bellevue occupent cet édifice contemporain.','67',false,false),
('canon-bel-bellevue-hilton','e3b1a662-bb68-576d-ba6d-5739df538774','bellevue','Bellevue Hilton',array['bellevuehilton'],'building','bellevue','bel-centre-de-bellevue',47.6152,-122.1896,'112th Avenue NE','Un hôtel de luxe avec trois restaurants. Le séjour donne accès au club de sport d’en face.','67',false,false),
('canon-bel-bellevue-pour-house','9363ec70-b147-5e49-bdb3-4d223cf113e4','bellevue','Bellevue Pour House',array['bellevuepourhouse'],'bar','bellevue','bel-overlake',47.641,-122.149,'NE 40th Street & 148th Avenue NE','Le vendredi, les habitués de cette taverne se pressent autour des combats de style libre.','67',false,false),
('canon-bel-bellevue-sleep-eat','8559959e-10fd-53cc-879c-2467c9ab44a6','bellevue','Bellevue Sleep & Eat',array['bellevuesleepeat'],'building','bellevue','bel-rosemont-beach',47.605,-122.115,'381 West Lake Sammamish Parkway SE','Un ancien entrepôt où des conteneurs ont été aménagés en chambres capsules à bas prix.','67',false,false),
('canon-bel-bellevue-square','398c49b2-6120-5cd5-9435-889c4978551c','bellevue','Bellevue Square',array['bellevuesquare'],'shop','bellevue','bel-vuecrest',47.6176,-122.2013,'NE 8th Street & Bellevue Way','Cinq niveaux de boutiques et de restaurants. Le soir, les clubs Angel Express et Dragon’s Roar prennent le relais.','68',false,false),
('canon-bel-cavilard-research-center','90716b88-bb6a-5a0f-8950-9b03f511dfde','bellevue','Cavilard Research Center',array['cavilardresearchcenter'],'lab','bellevue','bel-centre-de-bellevue',47.598,-122.183,'1302 118th Avenue SE','NeoNET a remis en service cet ancien campus de recherche de Mitsuhama.','68',false,false),
('canon-bel-the-classic-hotel-and-casinos','d14dc678-a563-52a7-a160-3c93774614c2','bellevue','The Classic Hotel and Casinos',array['classichotelandcasinos'],'building','bellevue','bel-phantom-lake',47.6169,-122.1444,'NE 8th Street & 148th Avenue NE','Chaque étage recrée un casino du vieux Las Vegas. L’accès à la Matrice se limite aux chambres.','68',false,false),
('canon-bel-cougar-mountain-hospital','5502253b-7769-539d-a6fc-4136ff6b58c0','bellevue','Cougar Mountain Hospital',array['cougarmountainhospital'],'hospital','bellevue','bel-newcastle',47.559,-122.111,'18910 SE 66th Street','Hôpital spécialisé dans les greffes et le remplacement d’organes.','68',false,false),
('canon-bel-degear-s-electronics','5b11ae61-1fc1-53b1-a1f6-6bc9ec47e7ad','bellevue','DeGear’s Electronics',array['degearselectronics'],'shop','bellevue','bel-phantom-lake',47.6169,-122.1444,'148th Avenue NE & NE 8th Street','Arnie DeGear vend des commlinks, des composants et des accessoires dans sa petite boutique indépendante.','69',false,false),
('canon-bel-ezell-s-southern-accent','94899120-2a1c-52de-bc4e-7b5c409a3bfa','bellevue','Ezell’s Southern Accent',array['ezellssouthernaccent'],'restaurant','bellevue','bel-juanita',47.702,-122.207,'100th Avenue NE & 116th Place NE','Poulet frit, petits pains et sauce à la saucisse font la réputation de ce restaurant du Sud.','69',false,false),
('canon-bel-gaeatronics','0e0724f2-03c7-53c5-8a08-829ef0df65e6','bellevue','Gaeatronics',array['gaeatronics'],'corporation','bellevue','bel-beaux-arts',47.6,-122.209,'119 West Groat Point Drive','Les jardins en terrasse du siège de Gaeatronics lui donnent la silhouette d’une colline boisée.','69',false,false),
('canon-bel-the-gates-casino','a3fc5663-65e9-55c8-8ca2-2e49bcec1c53','bellevue','The Gates Casino',array['gatescasino'],'building','bellevue','bel-beaux-arts',47.6017,-122.207,'830 SE Shoreland Drive','Sur la rive du lac, cet hôtel-casino propose des spectacles et deux grandes tables, salish et aztlane.','69',false,false),
('canon-bel-global-technologies','c4ab148e-8568-5ea8-9ea5-af3b78a2fa4d','bellevue','Global Technologies',array['globaltechnologies'],'corporation','bellevue','bel-beaux-arts',47.593,-122.205,'1903 South 100th Avenue SE','Cette filiale de NeoNET développe des logiciels de compétences et des programmes de simulation du comportement.','70',false,false),
('canon-bel-greenwoods-inn','46261637-5ad5-5ab9-8f72-5026fc71059d','bellevue','Greenwoods Inn',array['greenwoodsinn'],'building','bellevue','bel-centre-de-bellevue',47.6196,-122.185,'116th Avenue NE','Un établissement discret dont le service fait concurrence au Bellevue Hilton.','70',false,false),
('canon-bel-main-place-arcade','cebc6447-0d77-5b5d-a9bd-4404d8871222','bellevue','Main Place Arcade',array['mainplacearcade'],'shop','bellevue','bel-centre-de-bellevue',47.6101,-122.1895,'112th Avenue SE & Main Street','Une rue commerçante à l’ancienne, avec de petites enseignes, des cafés et des restaurants.','70',false,false),
('canon-bel-microdeck-industries','15081563-3b18-541a-bfc3-88a6fbc5c834','bellevue','Microdeck Industries',array['microdeckindustries'],'corporation','bellevue','bel-wilburton',47.61,-122.176,'Microdeck Plaza, Main Street & 124th Avenue NE','Le campus de l’éditeur de logiciels de la famille Gates emploie plusieurs générations d’habitants de Bellevue.','70',false,false),
('canon-bel-the-mogul','9a88788d-323f-521f-bc0c-d0cab3b48075','bellevue','The Mogul',array['mogul'],'restaurant','bellevue','bel-vuecrest',47.6174,-122.1966,'NE 8th Street & 108th Avenue','Hoshiar Pahal sert des spécialités indiennes et offre parfois à ses clients un spectacle d’illusions magiques.','70',false,false),
('canon-bel-neonet-labs','9414bd85-a1b7-5fa2-8c37-995c7780c087','bellevue','NeoNET Labs',array['neonetlabs'],'lab','bellevue','bel-centre-de-bellevue',47.604,-122.189,'SE 6th Street & 112th Avenue SE','Deux tours argentées abritent les équipes qui travaillent sur les interfaces entre cerveau et ordinateur.','71',false,false),
('canon-bel-overlake-medical-research-center','d8920773-db94-5bd5-a0f9-cdf3a7f3e507','bellevue','Overlake Medical Research Center',array['overlakemedicalresearchcenter'],'hospital','bellevue','bel-centre-de-bellevue',47.6226,-122.1853,'116th Avenue NE','Le plus grand hôpital du district étudie les maladies liées à la pollution.','71',false,false),
('canon-bel-powerline','607ff300-3762-505a-a93d-8136b2bf3326','bellevue','Powerline',array['powerline'],'bar','bellevue','bel-juanita',47.691,-122.209,'Market Street & 17th Avenue','Club privé de Kirkland. Une piste de danse et des bains occupent l’étage.','71',false,false),
('canon-bel-the-silver-fools','9f518647-3483-5f80-83fd-7b7a4bb6e586','bellevue','The Silver Fools',array['silverfools'],'restaurant','bellevue','bel-kirkland',47.689,-122.208,'Market Street & 14th Avenue NW','Dans une grande salle peu éclairée, on sert une cuisine allemande végétarienne et des bières locales.','71',false,false),
('canon-bel-thomas-vintners','c842ca11-10ba-5ba3-a65a-685a29b34675','bellevue','Thomas Vintners',array['thomasvintners'],'landmark','bellevue','bel-overlake',47.647,-122.159,'136th Place NE','Le vignoble familial se visite sous une immense coupole qui filtre les polluants atmosphériques.','71',false,false),
('canon-downtown-arcologycommercialandhousingenclaveache','fdac52cc-d7f2-5268-a47d-9a75a4137601','downtown','Arcology Commercial and Housing Enclave (ACHE)',array['arcologycommercialandhousingenclaveache','ache','arcologierenraku','renrakuarcology'],'landmark','downtown','downtown-core',47.6021,-122.334,'Ancienne arcologie Renraku · Downtown','Ancienne arcologie Renraku, reconvertie en enclave résidentielle et commerciale.','40',false,false),
('canon-downtown-alittlebitosaigon','1d8af1a2-439c-5f66-bbcc-865e3c61abdd','downtown','A Little Bit O’ Saigon',array['alittlebitosaigon'],'restaurant','downtown',null,47.5994,-122.3209,'South Jackson Street & Broadway','Petite adresse vietnamienne de South Jackson, plusieurs fois primée.','44',false,false),
('canon-downtown-alabastermaiden','8aedc5ec-6c6f-55bb-aeaa-8765c99ca49b','downtown','The Alabaster Maiden',array['alabastermaiden'],'bar','downtown','capitol-hill',47.6245,-122.3167,'East Mercer Street & 12th Avenue','Une statue de femme en albâtre marque l’entrée de ce club.','44',false,false),
('canon-downtown-seattlecenter','acedf9cd-7661-568f-b297-55ba12e75729','downtown','Seattle Center',array['seattlecenter'],'landmark','downtown','seattle-center',47.6219,-122.3501,'Seattle Center','Parc de l’ancienne Exposition universelle, entre théâtres, boutiques et attractions.','44',false,false),
('canon-downtown-auroravillage','77e2ca57-d85b-52f9-ad20-5c6154d390c9','downtown','Aurora Village',array['auroravillage'],'shop','downtown',null,47.7739,-122.3455,'1100 North 200th Street','Cinq niveaux de boutiques, de restaurants et de loisirs au nord de la ville.','45',false,false),
('canon-downtown-aztechnologypyramid','4f0ce991-e03a-58f0-ac47-c3750c03fbb3','downtown','The Aztechnology Pyramid',array['aztechnologypyramid'],'corporation','downtown','capitol-hill',47.622,-122.3209,'Broadway Avenue East & East Harrison Street (main entrance)','Entrée principale du complexe pyramidal d’Aztechnology.','45',false,false),
('canon-downtown-bigrhino','5756597b-57cb-5346-b288-880594623be3','downtown','The Big Rhino',array['bigrhino'],'restaurant','downtown','downtown-core',47.6058,-122.3368,'Seneca Street & First Avenue','Spécialités orks et portions généreuses au coin de Seneca.','46',false,false),
('canon-downtown-bluemoonlorestore','0ec7a7d6-b451-530c-ac28-f05666a4c1ae','downtown','The Blue Moon Lore Store',array['bluemoonlorestore'],'shop','downtown','university-district',47.6615,-122.3109,'16th Avenue & University Street','Boutique de fournitures magiques du quartier universitaire.','46',false,false),
('canon-downtown-bagleywrighttheatertheplayhouse','f14d7e30-25e6-5c2b-8362-16e7ea124a60','downtown','Bagley Wright Theater & The Playhouse',array['bagleywrighttheatertheplayhouse'],'landmark','downtown',null,47.6206,-122.3358,'Boren Avenue & West Thomas Street','Deux salles de théâtre, dont celle du Seattle Repertory Theater.','46',false,false),
('canon-downtown-cuttingedge','3e14f364-dfbe-5b96-b8b3-972e63975209','downtown','The Cutting Edge',array['cuttingedge'],'bar','downtown','international-district',47.597,-122.3251,'Maynard Avenue & South Lane Street','Bar et cabaret de l’International District.','47',false,false),
('canon-downtown-damians','a946d43f-c5b0-59c6-b9c3-106760b54a4e','downtown','Damian’s',array['damians'],'restaurant','downtown','belltown',47.6147,-122.3447,'Bell Street & Second Avenue','Restaurant familial de cuisine américaine.','47',false,false),
('canon-downtown-boscos','62311bc1-e167-51ba-9356-fa3cc4c8b988','downtown','Bosco’s',array['boscos'],'restaurant','downtown',null,47.6253,-122.3399,'Roy Street & Ninth Avenue','Grill elfique où l’on vient aussi regarder le sport.','47',false,false),
('canon-downtown-cafesport','b7b5c0e2-3738-5992-80d0-94ee8ac132cd','downtown','Cafe Sport',array['cafesport'],'restaurant','downtown','downtown-core',47.6112,-122.344,'Virginia Street & Western Avenue','Poissons et spécialités salish dans un décor de chalet.','47',false,false),
('canon-downtown-centerhouse','c61401b0-0f9f-5cda-be1c-74fd5ecb9fbb','downtown','Center House',array['centerhouse'],'shop','downtown','queen-anne',47.6253,-122.3486,'Roy Street & Fourth Avenue','Galerie commerciale de dix étages et restaurants du monde entier.','47',false,false),
('canon-downtown-chezogino','1618d974-0246-53c4-b28d-f1ac5d473350','downtown','Chez Ogino',array['chezogino'],'building','downtown','downtown-core',47.611,-122.342,'First Avenue & Stewart Street','Hôtel familial de milieu de gamme près du marché.','47',false,false),
('canon-downtown-clubpenumbra','3e70ab59-1697-5f4b-9a6f-f370492e097a','downtown','Club Penumbra',array['clubpenumbra'],'bar','downtown','international-district',47.6013,-122.3278,'Fifth Avenue & Yesler Way','Institution de la nuit de Seattle, à l’angle de Yesler Way.','47',false,false),
('canon-downtown-brackhaveninvestments','f6eef4a7-0fd1-5e22-9173-f89e8ab63943','downtown','Brackhaven Investments',array['brackhaveninvestments'],'corporation','downtown','downtown-core',47.6088,-122.3359,'3rd Avenue & Union Street','Bureaux de gestion de portefeuilles et de services financiers.','49',false,false),
('canon-downtown-edge','18a49d9a-d4bb-53a6-8f8a-87f82bc19827','downtown','The Edge',array['edge'],'restaurant','downtown','denny-triangle',47.6185,-122.339,'Ninth Avenue & Denny Way','Table elfique haut de gamme à la carte végétarienne.','49',false,false),
('canon-downtown-elliots','104edee8-1b55-54cf-8f93-3ac7a21deff8','downtown','Elliot’s',array['elliots'],'restaurant','downtown','pike-waterfront',47.6082,-122.3437,'Pier 60','Cuisine française sur les quais, avec et sans soja.','49',false,false),
('canon-downtown-dantesinferno','f1821df5-f1ed-54b6-8768-2eff9cc8fbad','downtown','Dante’s Inferno',array['dantesinferno'],'bar','downtown','downtown-core',47.6071,-122.33,'Fifth Avenue & Madison Street','Club à étages inspiré des cercles de l’Enfer de Dante.','49',false,false),
('canon-downtown-eyeoftheneedle','25dff774-c28c-50e4-a0f5-88e0e5e84ac5','downtown','The Eye of the Needle',array['eyeoftheneedle'],'restaurant','downtown','seattle-center',47.6205,-122.3493,'410 West Thomas Street','Restaurant panoramique au sommet de la Space Needle.','50',false,false),
('canon-downtown-evergreenkingdom','9ebe212a-531f-567d-88a1-9c359d31d3cc','downtown','Evergreen Kingdom',array['evergreenkingdom'],'landmark','downtown','seattle-center',47.6206,-122.3532,'West Thomas Street & Second Avenue','Parc d’attractions du Seattle Center.','50',false,false),
('canon-downtown-executivebodyenhancements','4d63e582-1651-528f-b4af-90b16bd275e3','downtown','Executive Body Enhancements',array['executivebodyenhancements'],'hospital','downtown','international-district',47.5991,-122.3275,'501 South Jackson Street','Clinique privée spécialisée dans les implants cybernétiques.','50',false,false),
('canon-downtown-exhibitionhall','804f023a-ba6d-545a-bd41-f49edf700bf9','downtown','Exhibition Hall',array['exhibitionhall'],'landmark','downtown','elven-district',47.622,-122.3639,'538 West Harrison Street','Hall de foires, de conventions et de salons professionnels.','50',false,false),
('canon-downtown-gatesundersoundhotel','770a26f1-06de-552f-b818-cb75903eb4ae','downtown','Gates Undersound Hotel',array['gatesundersoundhotel'],'building','downtown',null,47.6145,-122.355,'Pier 69','Les six niveaux inférieurs de cet hôtel sont immergés dans le détroit.','51',false,false),
('canon-downtown-graciesforribs','b4e518fa-0357-5f66-b225-406224eef6de','downtown','Gracie’s For Ribs',array['graciesforribs'],'restaurant','downtown','capitol-hill',47.6167,-122.3242,'Olive Street & Belmont Avenue','Le store rayé de cette maison de grillades se repère de loin.','51',false,false),
('canon-downtown-gravitybar','aff37304-81fa-55ec-a14c-bd7bc15e1394','downtown','The Gravity Bar',array['gravitybar'],'bar','downtown','downtown-core',47.611,-122.342,'Stewart Street & First Avenue','Bar de rencontres aux cocktails coûteux et au décor new-yorkais.','51',false,false),
('canon-downtown-federatedboeingfield','0d4dc42c-60eb-5809-bebf-4d9b7b371c5e','downtown','Federated Boeing Field',array['federatedboeingfield'],'transport','downtown','beacon-hill',47.5364,-122.3031,'Airport Way South','Terrain d’aviation de Federated Boeing et site d’essais aéronautiques.','51',false,false),
('canon-downtown-federatedboeingoffices','b0b85fc7-25e7-5ffd-94c5-de96c666131d','downtown','Federated Boeing Offices',array['federatedboeingoffices'],'corporation','downtown','georgetown',47.5492,-122.3217,'Corson Avenue & East Marginal Way','Tour de soixante-dix étages abritant les bureaux de Federated Boeing.','51',false,false),
('canon-downtown-federatedboeingshipyards','bae0ef58-2dc6-5391-a962-2e965e70566b','downtown','Federated Boeing Shipyards',array['federatedboeingshipyards'],'warehouse','downtown',null,47.5838,-122.3659,'SW Florida Street & Twenty-sixth Avenue SW','Chantiers navals et bancs d’essai pour hydroplanes et aéroglisseurs.','51',false,false),
('canon-downtown-freddiessalmoneatery','1b3befa4-0f3c-59d1-beab-9c557122bde4','downtown','Freddie’s Salmon Eatery',array['freddiessalmoneatery'],'restaurant','downtown','pike-waterfront',47.6074,-122.3425,'Pier 59','Gargote du front de mer décorée de filets de pêche.','51',false,false),
('canon-downtown-grouphealthcentralhospital','b17cc0d1-fb08-59a4-a0a4-20eb27ace258','downtown','Group Health Central Hospital',array['grouphealthcentralhospital'],'hospital','downtown','capitol-hill',47.619,-122.3119,'201 East Sixteenth Avenue','Hôpital historique de Capitol Hill, classé en 2048.','52',false,false),
('canon-downtown-harborviewhospital','1e75da9d-29e1-5ff6-b99c-10f8b76df988','downtown','Harborview Hospital',array['harborviewhospital'],'hospital','downtown','first-hill',47.6039,-122.3245,'325 Ninth Avenue','Service d’urgences réputé pour la prise en charge des grands brûlés.','52',false,false),
('canon-downtown-hauntedmug','ce3420e3-e5af-5760-89c0-1892dad69c63','downtown','The Haunted Mug',array['hauntedmug'],'cafe','downtown','downtown-core',47.605,-122.3339,'Madison Street & Second Avenue','Café connu pour les étranges phénomènes qui s’y produiraient.','52',false,false),
('canon-downtown-grayline','e38dec08-af70-537b-9fe7-bcf838041e21','downtown','The Gray Line',array['grayline'],'restaurant','downtown','pike-waterfront',47.6104,-122.3468,'Pier 63','Restaurant en partie immergé au large du quai.','52',false,false),
('canon-downtown-greenvillage','b3ee3cbd-3131-58af-9773-1de3dca75430','downtown','Green Village',array['greenvillage'],'restaurant','downtown','international-district',47.6,-122.3275,'South Main Street & Fifth Avenue South','Cuisine asiatique et américaine à prix modérés.','52',false,false),
('canon-downtown-infinity','9565295a-d425-5d6e-9ed8-dfe3383033e3','downtown','Infinity',array['infinity'],'bar','downtown','seattle-center',47.6228,-122.3518,'Seattle Center','Club du Seattle Center spécialisé dans les spectacles holographiques.','53',false,false),
('canon-downtown-ingersollandberkleytower','173d6763-8bbb-5be8-a6e6-32e70cdb975f','downtown','Ingersoll and Berkley Tower',array['ingersollandberkleytower'],'building','downtown',null,47.624,-122.3432,'Aurora Avenue North & Mercer Street','Gratte-ciel à terrasses où poussent des cultures en pleine ville.','53',false,false),
('canon-downtown-iopan','f884185a-801f-55eb-82d8-f4ab50bc5551','downtown','IO PAN!',array['iopan'],'shop','downtown','first-hill',47.6141,-122.3233,'E. Pike Street & Boylston Avenue','Librairie ésotérique spécialisée dans les traditions hermétiques européennes.','53',false,false),
('canon-downtown-hotelnikko','8eae142e-77fe-59e4-8121-d0917d58cdfc','downtown','Hotel Nikko',array['hotelnikko'],'building','downtown','downtown-core',47.6104,-122.3374,'Third Avenue & Pike Street','Hôtel de charme au décor asiatique.','53',false,false),
('canon-downtown-icarusdescending','4d85108d-8c15-509e-8084-ef7c4aa55a11','downtown','Icarus Descending',array['icarusdescending'],'restaurant','downtown',null,47.622,-122.3422,'Harrison Street & Dexter Avenue North','L’une des premières tables elfiques de Seattle.','53',false,false),
('canon-downtown-lingho','aa21056d-c37f-55ac-944e-d85a5f786243','downtown','Ling Ho',array['lingho'],'restaurant','downtown','first-hill',47.6071,-122.3237,'Cherry Street & Eighth Avenue','Cuisine chinoise et japonaise à prix raisonnables.','54',false,false),
('canon-downtown-lonestarsecuritybuilding','bbc59518-263f-5b1a-b7a2-8a46281e0a50','downtown','Lone Star Security Building',array['lonestarsecuritybuilding'],'security','downtown','downtown-core',47.6081,-122.3372,'Second Avenue & Union Street','Bureaux de Lone Star dans une pyramide tronquée de verre bleu.','54',false,false),
('canon-downtown-knutsonscountryhome','4cf8c615-72ee-5c0a-b5db-0a5be21b99bc','downtown','Knutson’s Country Home',array['knutsonscountryhome'],'restaurant','downtown','belltown',47.616,-122.3528,'Broad Street & Elliot Avenue','Cuisine familiale et ambiance de maison de campagne.','54',false,false),
('canon-downtown-laubensteinplaza','82067270-379d-5965-860c-229089d7aad5','downtown','Laubenstein Plaza',array['laubensteinplaza'],'building','downtown','denny-triangle',47.6125,-122.3335,'Sixth Avenue & Pike Street','Immeuble néo-déco dédié à l’artiste Laubenstein.','54',false,false),
('canon-downtown-leecheegarden','49d7341f-5072-562f-a3c6-abe775683058','downtown','Lee Chee Garden',array['leecheegarden'],'restaurant','downtown','queen-anne',47.6255,-122.3638,'Fifth Avenue West & Elliot Avenue','Petite table chinoise familiale, végétarienne et à base de soja.','54',false,false),
('canon-downtown-loustattoos','3b9fdc2c-376d-5233-abe2-9a7fd0eca099','downtown','Lou’s Tattoos',array['loustattoos'],'service','downtown','ravenna',47.6759,-122.3174,'Roosevelt Way NE & NE 65th Street','Salon de tatouage de Roosevelt Way.','55',false,false),
('canon-downtown-lucaspalace','2bc65868-1461-59af-9c2c-7056c09e1864','downtown','Lucas Palace',array['lucaspalace'],'building','downtown','belltown',47.6132,-122.3404,'Third Avenue & Virginia Street','Fleuron de la chaîne hôtelière Lucas.','55',false,false),
('canon-downtown-marcushovel','90ab7fc4-c25a-50a9-a9c5-8f2379d2d40a','downtown','Marcus’ Hovel',array['marcushovel'],'restaurant','downtown','denny-triangle',47.6167,-122.3339,'Virginia Street & Eighth Avenue','Restaurant familial à deux pas de la Huitième Avenue.','55',false,false),
('canon-downtown-matchsticks','2fd3e086-faa0-5d1a-9e9e-7bf1f142931e','downtown','Matchstick’s',array['matchsticks'],'bar','downtown','belltown',47.6185,-122.3482,'Fourth Avenue North & Denny Way','Club de jazz privé près du Seattle Center.','55',false,false),
('canon-downtown-metroplexprison','7ec57b0e-cebd-51a6-913e-d28d8b6f56ab','downtown','Metroplex Prison',array['metroplexprison'],'security','downtown','downtown-core',47.6085,-122.3295,'Sixth Avenue & Spring Street','Centre de détention du métroplexe.','56',false,false),
('canon-downtown-metroplexsupremecourtbuilding','27fd387e-fe11-59f9-bc13-d738d0148034','downtown','Metroplex Supreme Court Building',array['metroplexsupremecourtbuilding'],'landmark','downtown','downtown-core',47.6078,-122.3308,'Spring Street & Fifth Avenue','Siège de la Cour suprême du métroplexe depuis 2045.','56',false,false),
('canon-downtown-minerslanding','379e40d6-f30a-5df5-9912-d94e87304108','downtown','Miner’s Landing',array['minerslanding'],'restaurant','downtown','pike-waterfront',47.6104,-122.3468,'Pier 63','Restaurant à thème consacré au passé minier de la région.','56',false,false),
('canon-downtown-mitsuhamacomputertechnologiescomplex','cb4010db-9316-598a-bff8-a2e87348f8b8','downtown','Mitsuhama Computer Technologies Complex',array['mitsuhamacomputertechnologiescomplex'],'corporation','downtown','rainier-valley',47.541,-122.2885,'Martin Luther King, Jr. Way & Sixth-eighth Avenue South','Six tours noires et argentées dominent le campus de Mitsuhama.','56',false,false),
('canon-downtown-maximillions','e693eb32-d92d-5fb1-87da-ccdcc178d5a5','downtown','Maximillion’s',array['maximillions'],'restaurant','downtown','pike-waterfront',47.6114,-122.3481,'Pier 64','Gastronomie aztlane sur le front de mer.','56',false,false),
('canon-downtown-mayflowerparkhotel','ac2530c0-2f65-59a4-804a-687b8a25a696','downtown','The Mayflower Park Hotel',array['mayflowerparkhotel'],'building','downtown','downtown-core',47.6122,-122.3371,'Fourth Avenue & Pine Street','Hôtel du centre aménagé dans le style des années 1990.','56',false,false),
('canon-downtown-mckuensscrapandsalvageyard','007d6611-b698-51e4-8a9c-3e998d8e3a2b','downtown','McKuen’s Scrap and Salvage Yard',array['mckuensscrapandsalvageyard'],'service','downtown','downtown-core',47.6057,-122.3326,'Third Avenue & Madison Street','Casse et récupération de machines sur un terrain clôturé.','56',false,false),
('canon-downtown-metroplexhall','101b45a7-e860-535a-8658-2753cb4c5689','downtown','Metroplex Hall',array['metroplexhall'],'landmark','downtown','downtown-core',47.6079,-122.3329,'Fourth Avenue & Seneca Street','Le Charles Royer Building accueille l’administration du métroplexe.','56',false,false),
('canon-downtown-nightengalesbodyparts','d39c8c26-956f-552d-8505-c302d31136dd','downtown','Nightengale’s Body Parts',array['nightengalesbodyparts'],'hospital','downtown','elven-district',47.6199,-122.3552,'104 John Street','Clinique privée de standing derrière une façade vitrée de trois étages.','58',false,false),
('canon-downtown-northgatemall','b22e62aa-491d-5cd3-afd3-b82296d25118','downtown','Northgate Mall',array['northgatemall'],'shop','downtown','maple-leaf',47.7083,-122.328,'Northgate Way & First Avenue','Centre commercial haut de gamme et lieux de sortie nocturne.','58',false,false),
('canon-downtown-ohgiya','6ece0268-0384-53b2-a7e4-30960557a8d7','downtown','Ohgi-Ya',array['ohgiya'],'restaurant','downtown','international-district',47.6,-122.3286,'Fourth Avenue South & South Main Street','Restaurant sino-américain à la décoration éclectique.','58',false,false),
('canon-downtown-mitsuhamapublichealthhospital','8104e642-7c35-5edd-9749-6d71d5f0ac22','downtown','Mitsuhama Public Health Hospital',array['mitsuhamapublichealthhospital'],'hospital','downtown','beacon-hill',47.5921,-122.3173,'1200 Twelfth Avenue South','Hôpital public de Mitsuhama, spécialisé notamment dans la réadaptation.','58',false,false),
('canon-downtown-murphyslaw','f2ee7f22-f483-5741-b9a8-534fad25498a','downtown','Murphy’s Law',array['murphyslaw'],'bar','downtown','belltown',47.6159,-122.35,'Cedar Street & Western Avenue','Bar de quartier à l’ambiance interlope.','58',false,false),
('canon-downtown-newcenturysquarehotel','11bb4865-68f0-52e3-87c2-9dce3826dfd1','downtown','New Century Square Hotel',array['newcenturysquarehotel'],'building','downtown','downtown-core',47.6072,-122.3363,'Second Avenue & University Street','Hôtel du centre ouvert en 2050.','58',false,false),
('canon-downtown-pinkdoor','0ece5ef7-75be-5299-98bb-3b5f14bb631a','downtown','The Pink Door',array['pinkdoor'],'bar','downtown','downtown-core',47.6095,-122.342,'Pine Street & Western Avenue','Bar sans prétention près du marché de Pike Place.','59',false,false),
('canon-downtown-psychedelicpirate','a26a89d9-0fd5-5a59-a5f1-b2708a8dee8c','downtown','Psychedelic Pirate',array['psychedelicpirate'],'bar','downtown','university-district',47.6663,-122.3132,'University Way & Fifty-second Street','Club de musique où se produisent de jeunes groupes du quartier universitaire.','59',false,false),
('canon-downtown-otherplace','3b56f929-5d07-5fbd-9cf2-f69d5cc7fc55','downtown','The Other Place',array['otherplace'],'restaurant','downtown','downtown-core',47.6074,-122.3385,'First Avenue & Union Street','Cuisine de campagne française revisitée par la famille Rosellini.','59',false,false),
('canon-downtown-pacificsciencecenter','c9059f78-314d-5575-b8f4-fad643cc5eb0','downtown','Pacific Science Center',array['pacificsciencecenter'],'landmark','downtown','capitol-hill',47.6245,-122.3222,'East Mercer Street & Harvard Avenue','Centre de découverte des sciences sur East Mercer.','59',false,false),
('canon-downtown-pier62','2b78c3da-0c78-5942-a9b2-2daadd3a7615','downtown','Pier 62',array['pier62'],'landmark','downtown','pike-waterfront',47.6095,-122.3456,'Pier 62','Quai public du front de mer.','59',false,false),
('canon-downtown-pikeplacefarmersmarket','e6056f7a-8dbb-5e91-8798-53a1021da1dd','downtown','Pike Place Farmer’s Market',array['pikeplacefarmersmarket'],'shop','downtown','downtown-core',47.609,-122.34,'Pike Street & First Avenue','Marché historique au pied de Pike Street.','59',false,false),
('canon-downtown-seasourcearchivesdowntownbranch','4a6d59e1-8e21-546e-93cd-0d16fe43c3f3','downtown','SeaSource Archives, Downtown Branch',array['seasourcearchivesdowntownbranch'],'service','downtown','downtown-core',47.6079,-122.3329,'Seneca Street & Fourth Avenue','Archives de SeaSource dans l’ancienne bibliothèque publique.','60',false,false),
('canon-downtown-seattleaquarium','4b647da0-687b-513a-bd7d-a578a853aa35','downtown','Seattle Aquarium',array['seattleaquarium'],'landmark','downtown','pike-waterfront',47.6114,-122.3481,'Pier 64','Aquarium consacré à la vie marine du Puget Sound.','60',false,false),
('canon-downtown-seattleartmuseumpavilion','4724a22d-4013-528c-93d6-b1f1d14495f4','downtown','Seattle Art Museum Pavilion',array['seattleartmuseumpavilion'],'landmark','downtown','capitol-hill',47.6301,-122.3144,'1401 East Observatory Drive','Pavillon du musée d’art dans le parc de Volunteer Park.','60',false,false),
('canon-downtown-purplehaze','b18b18f2-f7db-5b1d-941c-924fea5b7610','downtown','The Purple Haze',array['purplehaze'],'restaurant','downtown','belltown',47.6128,-122.3483,'Bell Street & Elliot Avenue','Spécialités pueblos sur Elliott Avenue.','60',false,false),
('canon-downtown-renos','7a2b2fe1-510a-5450-a568-4482898b5be9','downtown','Reno’s',array['renos'],'bar','downtown','denny-triangle',47.617,-122.3431,'Battery Street & Fourth Avenue','Bar-grill décoré de souvenirs de combat à moto.','60',false,false),
('canon-downtown-renrakuomnidome','940bb425-a0fb-5630-8c5b-d4393b34f04b','downtown','The Renraku Omnidome',array['renrakuomnidome'],'landmark','downtown','pike-waterfront',47.6114,-122.3481,'Pier 64','Salle de projection aménagée dans un ancien entrepôt près de l’aquarium.','60',false,false),
('canon-downtown-rentonmall','346481da-152d-5fa1-9080-d6741e198039','downtown','Renton Mall',array['rentonmall'],'shop','renton',null,47.4799,-122.2166,'Rainier Avenue South & Houser Way South','Quatre niveaux de boutiques pour les familles, à Renton.','60',false,false),
('canon-downtown-runrunshaws','f6ab946d-d3d3-595a-b8f8-94ac49364ed8','downtown','Run Run Shaw’s',array['runrunshaws'],'restaurant','downtown','international-district',47.5974,-122.3263,'South Weller Street & Sixth Avenue South','Plats chinois à emporter, servis rapidement et à petit prix.','60',false,false),
('canon-downtown-seattlehilton','1b9f066e-dfaa-5c36-931b-a9fdd6486769','downtown','Seattle Hilton',array['seattlehilton'],'building','downtown','downtown-core',47.61,-122.3311,'Sixth Avenue & University Street','Grand hôtel de luxe au cœur du quartier des affaires.','61',false,false),
('canon-downtown-seattleoperahouse','05dd5d56-9e9b-55d5-b0e4-9118f4637751','downtown','Seattle Opera House',array['seattleoperahouse'],'landmark','downtown','queen-anne',47.6267,-122.3461,'800 North Taylor Avenue','Salle de l’orchestre symphonique, de l’opéra et du ballet de Seattle.','61',false,false),
('canon-downtown-seattleuniversity','279bc977-23e9-55aa-b3ca-4603ce55975c','downtown','Seattle University',array['seattleuniversity'],'landmark','downtown','first-hill',47.6094,-122.3205,'1701 Broadway','Campus universitaire sur Broadway, à l’est du centre.','61',false,false),
('canon-downtown-seattlecoliseum','89745689-069b-5689-848a-822c9e92b283','downtown','Seattle Coliseum',array['seattlecoliseum'],'landmark','downtown','seattle-center',47.622,-122.354,'250 North First Avenue','Salle omnisports et terrain des Transonics de Seattle.','61',false,false),
('canon-downtown-seattleconventionandtradecenter','aecaee17-0406-5772-b621-f05fbb083147','downtown','Seattle Convention and Trade Center',array['seattleconventionandtradecenter'],'landmark','downtown','denny-triangle',47.613,-122.3319,'Eighth Avenue & Pike Street','Centre de congrès et d’expositions construit au-dessus de l’I-5.','61',false,false),
('canon-downtown-seattlefederalbuilding','3021c0d2-1656-5cef-9970-3451e0ca9691','downtown','Seattle Federal Building',array['seattlefederalbuilding'],'landmark','downtown','downtown-core',47.6058,-122.3368,'Seneca Street & First Avenue','Services fédéraux des UCAS, dont les bureaux des passeports.','61',false,false),
('canon-downtown-spaceneedle','7f55cc9d-d2d7-5bbd-8fe7-e78b15bc6fc0','downtown','The Space Needle',array['spaceneedle'],'landmark','downtown','seattle-center',47.6205,-122.3493,'410 West Thomas Street','Tour d’observation de 185 mètres dans le Seattle Center.','62',false,false),
('canon-downtown-stouffermadisonhotel','26585998-27f0-5152-8f79-795dc77b30f1','downtown','Stouffer-Madison Hotel',array['stouffermadisonhotel'],'building','downtown','downtown-core',47.6078,-122.3287,'Sixth Avenue & Madison Street','Hôtel de milieu de gamme fréquenté par les voyageurs d’affaires.','62',false,false),
('canon-downtown-sybrespace','9aa2f5c6-251b-51c1-b860-027fb17a90a7','downtown','Sybrespace',array['sybrespace'],'bar','downtown','downtown-core',47.6071,-122.3258,'Seventh Avenue & Columbia Street','Club dont le décor prend vie en réalité augmentée.','62',false,false),
('canon-downtown-seattletacomainternationalairport','4fbe2b7b-a657-5512-ab2c-37fe0a3f8c93','downtown','Seattle-Tacoma International Airport',array['seattletacomainternationalairport'],'transport','downtown',null,47.4437,-122.2964,'Perimeter Road','Aéroport international de Sea-Tac, terminaux voyageurs et fret.','62',false,false),
('canon-downtown-sewardclub','c9157b5b-12a7-5f64-a03a-9fa8976b1f3b','downtown','Seward Club',array['sewardclub'],'bar','downtown','beacon-hill',47.5507,-122.2966,'Juneau Street & Twenty-eighth Avenue South','Club de jeux de Juneau Street.','62',false,false),
('canon-downtown-universityhospital','2fe5fcfb-67e6-5a00-9d97-5e4400dea1c8','downtown','University Hospital',array['universityhospital'],'hospital','downtown',null,47.6497,-122.3078,'1959 Pacific Avenue','Centre hospitalier universitaire de soins et de recherche.','63',false,false),
('canon-downtown-universityofwashington','41b4b0bb-eefd-513a-9a5b-aa90d5f5070b','downtown','University of Washington',array['universityofwashington'],'landmark','downtown','university-district',47.6553,-122.3049,'Montlake Boulevard NE','Campus principal de l’université de Washington, surnommée U-Dub.','63',false,false),
('canon-downtown-takuris','9b840982-189c-5b88-915c-a6f974066c45','downtown','Takuri’s',array['takuris'],'restaurant','downtown','downtown-core',47.6057,-122.3305,'Marion Street & Fourth Avenue','Cuisine japonaise dans la tradition des grandes tables de Néo-Tokyo.','63',false,false),
('canon-downtown-tamsundertheneedle','f6c355b6-589f-556a-8638-caa6bd2e1aa7','downtown','Tam’s Under the Needle',array['tamsundertheneedle'],'restaurant','downtown','belltown',47.6185,-122.3472,'Denny Way & Fifth Avenue','Bistro aux influences asiatiques au pied du Seattle Center.','63',false,false),
('canon-downtown-ticklers','43b310fe-ca54-50b5-81d8-a90822c86497','downtown','Tickler’s',array['ticklers'],'bar','downtown','west-seattle',47.5796,-122.4094,'Alki Avenue SW','Cabaret indépendant sur la plage d’Alki.','63',false,false),
('canon-downtown-sportsbar','afd36607-281a-50af-8295-9dc44c03e56f','downtown','THE Sports Bar',array['sportsbar'],'bar','downtown','downtown-core',47.6114,-122.3282,'University Street & Terry Avenue','Bar-grill avec retransmissions sportives sur grand écran.','63',false,false),
('canon-downtown-warwickhiltonhotel','e2a09607-d005-5563-8990-dd9b69f7c051','downtown','Warwick-Hilton Hotel',array['warwickhiltonhotel'],'building','downtown','denny-triangle',47.6146,-122.3401,'Fourth Avenue & Lenora Street','Hôtel de vingt étages au décor du XXᵉ siècle.','64',false,false),
('canon-downtown-westcoasthamlinhotel','e6cc2d5e-818c-5aa7-b5e3-1d41442cf56f','downtown','West Coast Hamlin Hotel',array['westcoasthamlinhotel'],'building','downtown','denny-east',47.6148,-122.3319,'Eighth Avenue & Pine Street','Hôtel de centre-ville à l’angle de Pine Street.','64',false,false),
('canon-downtown-westinseattle','1b16feb5-8ed5-5a9c-9768-782557c5d4d7','downtown','The Westin Seattle',array['westinseattle'],'building','downtown','denny-triangle',47.6138,-122.3368,'Fifth Avenue & Steward Street','Établissement phare du groupe Westin International.','64',false,false),
('canon-downtown-wuxingtowers','acaf8d97-1b97-5df4-945f-6ca6849a0ffd','downtown','Wuxing Towers',array['wuxingtowers'],'corporation','downtown','university-district',47.6652,-122.3174,'Roosevelt Way and Fiftieth Street','Tours jumelles de verre et de métal aux couleurs de Wuxing.','64',false,false),
('canon-downtown-wyliesgalainn','ef0d7c4a-4ea2-5e8e-ae4d-24fe5ad71e1b','downtown','Wylie’s Gala Inn',array['wyliesgalainn'],'building','downtown','downtown-core',47.6111,-122.3361,'Fourth Avenue & Pike Street','Hôtel au décor inspiré des années 1930.','64',false,false),
('canon-downtown-youshouldnoteatsomuch','aaeb4d4d-7d9c-5ac8-a92c-7cb416436b1d','downtown','You Should Not Eat So Much!',array['youshouldnoteatsomuch'],'restaurant','downtown','pike-waterfront',47.6082,-122.3437,'Pier 60','Buffet familial à volonté sur le quai.','64',false,false),
('campaign-lotus','483232c0-e00a-5464-942f-3979f1707e73','puyallup','Golden Lotus',array['goldenlotus'],'restaurant','puyallup','puyallup-loveland',47.145,-122.268,'','Restaurant tenu par Zhang Wei à Loveland. La cuisine a meilleure réputation que le quartier.',null,true,false),
('campaign-zap','cdd58fcf-3f04-5612-90d1-237198676c5e','renton','Zap n Run',array['zapnrun'],'bar','renton',null,47.478,-122.194,'','Bar animé de Renton. Les habitués se partagent le comptoir et quelques alcôves à l’écart du passage.',null,true,false),
('campaign-destiny','83bebec8-973a-5e56-a126-a6142b126843','downtown','Destiny High Clinic',array['destinyhighclinic'],'hospital','downtown','first-hill',47.608,-122.319,'','Clinique privée de First Hill spécialisée en traumatologie et en régénération tissulaire.',null,true,false),
('campaign-samedi','0c9e7357-db14-53db-bd8c-9bfdfa701448','tacoma','Immeuble des Barons Samedi',array['immeubledesbaronssamedi','qgdesbaronssamedi','ancienqgdesbaronssamedi'],'building','tacoma','tac-south-tacoma',47.183,-122.417,'','Immeuble de South Tacoma connu comme le quartier général de Big Tonton.',null,true,false),
('campaign-jude','51c733a0-a09d-5ce0-9eec-ef12d80a1ae2','redmond','St Jude’s Hospital',array['stjudeshospital','stjudes','stjudehospital'],'church','redmond','redmond-bargain-basement',47.656,-122.087,'','Ancienne église de Bargain Basement reconvertie en hôpital communautaire. Le Cardinal y fait respecter une trêve entre les gangs.',null,true,false),
('campaign-sushi','7fa68af8-ac4a-57e0-9e5b-2d7f52528efd','downtown','Restaurant de sushis',array['restaurantdesushis'],'restaurant','downtown','international-district',47.599,-122.328,'','Restaurant discret de l’International District où l’équipe a rencontré M. Johnson.',null,true,false),
('campaign-night','8bb5a1fd-5007-5815-89ba-c2653d3c0b27','downtown','The Nightingale',array['nightingale','nightingale'],'bar','downtown','international-district',47.597,-122.325,'','Bar de quartier tenu par Kenji Watanabe dans l’International District. Lumière basse et mobilier usé.',null,true,false),
('campaign-west','5c71dee3-1afa-54b1-8e1c-b6f7e7a93cd7','downtown','Westbridge Plaza',array['westbridgeplaza'],'building','downtown','belltown',47.616,-122.35,'','Ensemble de bureaux en rénovation à Belltown. L’équipe a retrouvé la première moto dans le parking de service.',null,true,false),
('campaign-nails','655833b5-2504-5bd0-9f04-78f349aeb5dc','downtown','Nail Salon',array['nailsalon'],'shop','downtown','downtown-core',47.609,-122.335,'','Salon de manucure à la devanture discrète. Un cercle de jeu semi-privé occupe les salles du fond.',null,true,false),
('campaign-silo','e5d92643-a2ad-50d0-9c78-3d2cf1e0770e','downtown','SILO',array['silo','specialinvestigationsliaisonoffice'],'police','downtown','downtown-core',47.605,-122.331,'','Special Investigations Liaison Office. L’inspecteur Mori travaille dans ce bâtiment administratif de Knight Errant.',null,false,true);

-- Dernier séparateur identique à celui de readTac et decodeBadge.
create function pg_temp.ec_fields(s text, sep text) returns jsonb language plpgsql as $f$
declare k int := strpos(reverse(s),reverse(sep)); v jsonb;
begin
  if k=0 then return '{}'::jsonb; end if;
  v:=right(s,k-1)::jsonb;
  if jsonb_typeof(v) is distinct from 'object' then raise exception 'Métadonnées invalides'; end if;
  return v;
end $f$;
insert into ec_poi_015.zone (code,separator,body,fields)
select d.code, sep, case when strpos(d.description,sep)=0 then d.description
  else left(d.description,length(d.description)-strpos(reverse(d.description),reverse(sep))+1-length(sep)) end,
  pg_temp.ec_fields(d.description,sep)
from public.districts d
cross join lateral (select E'\n\n[Emerald City · '||case d.code when 'tacoma' then 'Tacoma' else d.code end||E' 2075]\n' as sep) s
where d.code in (select owner_code from ec_inputs);

create temporary table ec_existing on commit drop as
select p.id, pg_temp.ec_fields(p.description,E'\n\n[Emerald City · POI 2075]\n')->>'origin' as origin,
  regexp_replace(regexp_replace(lower(normalize(p.name,NFD)) collate "C",'[^a-z0-9]','','g'),'^the','') as k
from ec_poi_015.pois p;
do $import$
declare
  r record; changes jsonb; found_ids uuid[]; cat text; fk text; meta jsonb;
  badge constant text:=E'\n\n[Emerald City · POI 2075]\n';
begin
  if (select count(*) from ec_inputs)<>218 or
     exists (select from ec_inputs i left join ec_poi_015.zone z on z.code=i.owner_code where z.code is null)
     then raise exception 'Catalogue ou districts incomplets'; end if;
  for r in select i.*, z.fields->i.origin as custom from ec_inputs i
           join ec_poi_015.zone z on z.code=i.owner_code order by i.origin
  loop
    changes:=coalesce(r.custom,'{}'::jsonb);
    select array_agg(e.id) into found_ids from ec_existing e
      where e.id=r.uid or e.origin=r.origin or e.k=any(r.keys);
    if cardinality(found_ids)>1 then
      raise exception 'Correspondances multiples pour %. Aucune modification validée.',r.title;
    elsif found_ids is not null then
      insert into ec_poi_015.journal(origin,owner_code,action,poi_id)
        values(r.origin,r.owner_code,'conservé',found_ids[1]);
    elsif coalesce((changes->>'managed')::boolean,false) then
      insert into ec_poi_015.journal(origin,owner_code,action)
        values(r.origin,r.owner_code,'retiré');
    else
      -- Le type graphique et le quartier local sont conservés dans le format de la carte.
      select c.code into cat from public.poi_categories c
        where c.code in (r.icon,'service','building','landmark')
        order by case c.code when r.icon then 0 when 'service' then 1 when 'building' then 2 else 3 end limit 1;
      select n.code into fk from public.neighborhoods n where n.code=r.area and n.district_code=r.district;
      if r.district='downtown' and r.area is not null and fk is null then
        raise exception 'Quartier Downtown absent pour %', r.title;
      end if;
      meta:=jsonb_strip_nulls(jsonb_build_object(
        'visited',coalesce((changes->>'visited')::boolean,r.visited),
        'known',coalesce((changes->>'known')::boolean,r.known),
        'icon',r.icon,'origin',r.origin,'guidePage',r.guide_page,
        'scenario',case when r.guide_page is null then true end,
        'localArea',case when fk is null then r.area end));
      insert into public.pois(id,name,category_code,district_code,neighborhood_code,latitude,longitude,
                              address,description,discord_url,status)
      values (r.uid,r.title,cat,r.district,fk,r.lat,r.lng,r.address,
              coalesce(changes->>'description',r.body)||badge||meta::text,
              nullif(changes->>'discord_url',''),'published');
      insert into ec_poi_015.journal(origin,owner_code,action,poi_id,after_row)
        select r.origin,r.owner_code,'ajouté',p.id,to_jsonb(p) from public.pois p where p.id=r.uid;
    end if;
  end loop;
  if exists (select poi_id from ec_poi_015.journal where poi_id is not null group by poi_id having count(*)>1)
    then raise exception 'Une fiche correspond à plusieurs entrées du guide'; end if;
end $import$;

-- Les anciens onglets respectent les marqueurs managed. Aucune information MJ ne figure ici.
update ec_poi_015.zone z set after_text=z.body||z.separator||
  (z.fields || (select jsonb_object_agg(i.origin,jsonb_build_object('managed',true)) from ec_inputs i where i.owner_code=z.code)
    || case when z.code='downtown' then '{"_ecPoiSource":"supabase-v15"}'::jsonb else '{}'::jsonb end)::text;
update public.districts d set description=z.after_text from ec_poi_015.zone z where d.code=z.code;

do $integrity$
begin
  if (select count(*) from ec_poi_015.journal)<>218
    or (select count(*) from public.pois)<>(select count(*) from ec_poi_015.pois)+(select count(*) from ec_poi_015.journal where action='ajouté')
    or exists(select from ec_poi_015.pois b left join public.pois p on p.id=b.id where to_jsonb(b) is distinct from to_jsonb(p))
    or exists(select from ec_poi_015.poi_private b full join public.poi_private p on p.poi_id=b.poi_id where to_jsonb(b) is distinct from to_jsonb(p))
    or exists(select from ec_poi_015.zone z left join public.districts d on d.code=z.code where d.description is distinct from z.after_text)
    then raise exception 'Contrôle des fiches échoué, import annulé'; end if;
  perform set_config('ec015.visible',(select count(*)::text from public.pois where status='published'),true);
  perform set_config('ec015.total',(select count(*)::text from public.pois),true);
  perform set_config('ec015.notes',(select count(*)::text from public.poi_private),true);
  perform set_config('ec015.gm',(select user_id::text from emerald_private.gm_users order by user_id limit 1),true);
end $integrity$;

-- Test en lecture des trois profils. Pas de compte créé, pas de changement de politique.
set local role anon;
set local "request.jwt.claim.sub" = '';
set local "request.jwt.claims" = '{"role":"anon"}';
do $anon$
begin
  if exists(select from public.pois where status<>'published')
    or (select count(*) from public.pois)<>current_setting('ec015.visible')::bigint
    or has_table_privilege(current_user,'public.poi_private','SELECT')
    or has_table_privilege(current_user,'public.pois','INSERT,UPDATE,DELETE')
    or has_schema_privilege(current_user,'ec_poi_015','USAGE')
    or not exists (select from public.districts where code='downtown' and description like '%"supabase-v15"%')
  then raise exception 'Contrôle des droits visiteur échoué'; end if;
end $anon$;
reset role;
set local role authenticated;
set local "request.jwt.claim.sub" = '00000000-0000-4000-8000-000000000099';
set local "request.jwt.claims" = '{"role":"authenticated","sub":"00000000-0000-4000-8000-000000000099"}';
do $member$
begin
  if public.is_gm() is distinct from false or exists(select from public.poi_private)
    or has_schema_privilege(current_user,'ec_poi_015','USAGE')
    or exists(select from public.pois where status<>'published')
    or (select count(*) from public.pois)<>current_setting('ec015.visible')::bigint
  then raise exception 'Contrôle des droits joueur échoué'; end if;
end $member$;
reset role;
set local role authenticated;
do $gm$
begin
  perform set_config('request.jwt.claim.sub',current_setting('ec015.gm'),true);
  perform set_config('request.jwt.claims',jsonb_build_object('role','authenticated','sub',current_setting('ec015.gm'))::text,true);
  if public.is_gm() is distinct from true
    or (select count(*) from public.pois)<>current_setting('ec015.total')::bigint
    or (select count(*) from public.poi_private)<>current_setting('ec015.notes')::bigint
  then raise exception 'Contrôle des droits MJ échoué'; end if;
end $gm$;
reset role;
drop function pg_temp.ec_fields(text,text);
commit;

select 'Migration 0.15 validée' as resultat, count(*) as controles,
  count(*) filter(where action='ajouté') as ajoutes,
  count(*) filter(where action='conservé') as deja_en_base,
  count(*) filter(where action='retiré') as anciens_retraits,
  (select count(*) from public.pois) as total_poi,
  (select count(*) from public.poi_private) as fiches_mj
from ec_poi_015.journal;
