-- Emerald City 2075 | S01E04 — Time Is Running Out
-- Supabase SQL Editor : exécuter le fichier entier une seule fois.
-- Import compatible avec v0.14.2. Aucun changement de schéma ni de permissions.
-- Tous les nouveaux lieux : Standby, non visités, invisibles aux joueurs.
-- Le drapeau "known" les rattache au calque Campagne dans la version actuelle.
-- Positions approximatives et adresses fictives pour la campagne.
-- Les noms existants et les identifiants fixes sont contrôlés :
-- aucune fiche existante, note ou association n'est écrasée.

BEGIN;

WITH lieux (
    id, nom, district, quartier, secteur_local, categorie, latitude, longitude,
    adresse, description, notes_mj, recherche
) AS (
    VALUES
    ('ad974ce2-985a-4bdb-b536-2c575cf63ab1'::uuid,
     'Résidence de Martin Board', 'bellevue', NULL::text, 'bel-vuecrest', 'building',
     47.618, -122.204, '9808 Hilltop Road, Bellevue',
     $$Maison individuelle de standing dans un secteur résidentiel calme de Vuecrest, avec jardin privé, garage et contrôle d’accès résidentiel.$$,
     $$S01E04. Associé fondateur de Board & Vellum. Propriétaire de la résidence, fêté lors de la réception à Meridian House. Fiche à conserver uniquement si aucun POI résidentiel de Board n’existe déjà. Emplacement à ajuster pour conserver la proximité prévue avec Silk.$$,
     'martin[[:space:]]+board|((résidence|residence|maison|domicile|appartement|villa)[^/]*board)|^board$'),
    ('ad974ce2-985a-4bdb-b536-2c575cf63ab2'::uuid,
     'Résidence d’Evan Vellum', 'downtown', 'magnolia', NULL, 'building',
     47.644, -122.405, '2842 Magnolia Boulevard W, Seattle',
     $$Villa contemporaine sur les hauteurs de Magnolia, avec vue sur le Puget Sound. L’architecture associe verre, béton et matériaux composites. Jardin privatif et garage intégré.$$,
     $$S01E04. Associé fondateur de Board & Vellum. Niveau de vie luxueux proposé. Le coffre du cabinet se trouve dans son bureau professionnel, à Meridian House, et non à son domicile. Il est l’une des quatre personnes habilitées à l’ouvrir.$$,
     'evan[[:space:]]+vellum|((résidence|residence|maison|domicile|appartement|villa)[^/]*vellum)|^vellum$'),
    ('ad974ce2-985a-4bdb-b536-2c575cf63ab3'::uuid,
     'Résidence de Nadia Kessler', 'bellevue', NULL, 'bel-kirkland', 'building',
     47.666, -122.207, '826 Lake Street S, Kirkland',
     $$Appartement haut de gamme au dernier étage d’une résidence dominant le lac Washington. Parking souterrain, conciergerie, espaces communs surveillés et terrasse privative.$$,
     $$S01E04. Troisième associée du cabinet, impliquée dans les projets récents et l’organisation de la soirée. Niveau de vie élevé proposé. Habilitée à ouvrir le coffre.$$,
     'nadia[[:space:]]+kessler|((résidence|residence|maison|domicile|appartement|villa)[^/]*kessler)|^kessler$'),
    ('ad974ce2-985a-4bdb-b536-2c575cf63ab4'::uuid,
     'Résidence d’Isabel Torres', 'downtown', 'wallingford', NULL, 'building',
     47.662, -122.334, '4518 Meridian Avenue N, Seattle',
     $$Petite maison mitoyenne rénovée, bien entretenue, dans un quartier résidentiel de Wallingford. Elle dispose d’une cour privative et d’une place de stationnement.$$,
     $$S01E04. Responsable des archives de Board & Vellum, habilitée à ouvrir le coffre. Niveau de vie moyen proposé. Elle supervise la remise des archives à Northline ; retour prévu au cabinet à 5 h 20. Si elle est absente, adapter la collecte en conséquence.$$,
     'isabel[[:space:]]+torres|((résidence|residence|maison|domicile|appartement|villa)[^/]*torres)|^torres$'),
    ('ad974ce2-985a-4bdb-b536-2c575cf63ab5'::uuid,
     'Northline Secure Transit — QG', 'downtown', 'interbay', NULL, 'corporation',
     47.649, -122.377, '3220 16th Avenue W, Seattle',
     $$Siège opérationnel d’une société indépendante spécialisée dans le transport sécurisé de biens sensibles, de valeurs et de documents confidentiels. Le complexe réunit les bureaux, le centre de supervision, les garages de la flotte et des espaces de stockage sécurisés.$$,
     $$S01E04. Northline est mandatée par Board & Vellum pour transférer le contenu du coffre pendant le réaménagement du bureau de Vellum. Gareth Ward dirige l’équipe de collecte. Le siège d’Interbay abrite également le dépôt sécurisé de destination. Plurk pourrait connaître le site de vue depuis son hangar dans le secteur, sans connaître le contrat.$$,
     'northline'),
    ('ad974ce2-985a-4bdb-b536-2c575cf63ab6'::uuid,
     'Velvet Events & Hospitality — QG', 'downtown', 'georgetown', NULL, 'corporation',
     47.550, -122.320, '5824 Airport Way S, Seattle',
     $$Société événementielle indépendante spécialisée dans les réceptions corporatistes, les soirées privées et les lancements de produits haut de gamme. Installée dans un bâtiment industriel réhabilité, Velvet dispose de ses propres cuisines professionnelles, de réserves, d’ateliers de préparation et de véhicules logistiques.$$,
     $$S01E04. Velvet assure la réception de Martin Board sur le rooftop de Meridian House : restauration en interne, boissons, mobilier, décoration, animation, technique et personnel de service. L’entreprise emploie des permanents et des extras. Décision de campagne : prestataire unique remplaçant Table Seven Events et Mosaic Stage, qui figuraient séparément dans l’annexe initiale.$$,
     'velvet[[:space:]]+events')
), insere AS (
    INSERT INTO public.pois (
        id, name, category_code, district_code, neighborhood_code,
        latitude, longitude, address, description, status
    )
    SELECT l.id, l.nom, l.categorie, l.district,
           -- Un code local Bellevue vit dans le badge et non dans la FK.
           CASE WHEN EXISTS (
               SELECT 1 FROM public.neighborhoods n
               WHERE n.code = l.quartier AND n.district_code = l.district
           ) THEN l.quartier ELSE NULL END,
           l.latitude, l.longitude, l.adresse,
           l.description || E'\n\n[Emerald City · POI 2075]\n' ||
           jsonb_strip_nulls(jsonb_build_object(
               'visited', false,
               'known', true,
               'icon', l.categorie,
               'localArea', l.secteur_local
           ))::text,
           'standby'
    FROM lieux l
    WHERE NOT EXISTS (
        SELECT 1 FROM public.pois p
        WHERE p.id = l.id OR p.name ~* l.recherche
    )
    ON CONFLICT (id) DO NOTHING
    RETURNING id, name
), notes AS (
    INSERT INTO public.poi_private (poi_id, episode, notes)
    SELECT i.id, 'S01E04', l.notes_mj
    FROM insere i JOIN lieux l ON l.id = i.id
    ON CONFLICT (poi_id) DO NOTHING
    RETURNING poi_id
)
SELECT l.nom AS lieu,
       CASE WHEN i.id IS NULL THEN 'Déjà présent — conservé'
            WHEN n.poi_id IS NOT NULL THEN 'Ajouté en Standby + notes MJ'
            ELSE 'Ajouté en Standby' END AS resultat
FROM lieux l
LEFT JOIN insere i ON i.id = l.id
LEFT JOIN notes n ON n.poi_id = i.id
ORDER BY l.nom;

COMMIT;
