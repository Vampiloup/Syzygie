-- sim.creation_partie.placer_orbitals.lua

local registre =                  require("core.registre")

local TAU = 2 * math.pi
local NB_ZONES = 4

local CFG = {         -- Données pour calcul température orbite.
    pas      = 0.8,   -- niveaux de température gagnés par orbite (orbite 1 → 5 : 3.2 niveaux)
    gain     = 0.75,   -- décalage par unité de ln(luminosité) : l'effet "couleur d'étoile"
    sigma    = 0.75,  -- dispersion autour de la moyenne
}

local function generer_taille(g)
    local taille = {}
    for k = 1, 5 do
        taille[k] = g:random(1, 5)
    end
    return taille
end

local function generer_humidite(g)
    local eau = {}
    for k = 1, 5 do
        eau[k] = g:random(1, 5)
    end
    return eau
end

local function gauss(g)                     -- Box-Muller, 2 tirages par appel (flux stable)
    local u1, u2 = 1 - g:random(), g:random()   -- 1 - u1 évite log(0)
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

local function temperature_moyenne(lum, k)  -- sans clamp : le clamp final suffit
    return 3 - CFG.pas * (k - 3) + CFG.gain * math.log(lum)
end

local function generer_temperatures(couleur, g)
    local lum = registre.get_field("etoiles_type", couleur, "luminosite")
    if not lum or lum <= 0 then error("luminosite invalide pour: " .. tostring(couleur)) end
    local temps = {}
    for k = 1, 5 do                         -- 5 tirages, orbites vides comprises
        local x = temperature_moyenne(lum, k) + CFG.sigma * gauss(g)
        temps[k] = math.max(1, math.min(5, math.floor(x + 0.5)))
    end
    table.sort(temps, function(a, b) return a > b end)
    return temps
end


local function generer_phases(ph)
    local phases = {}
    for o = 1, 5 do                       -- 5 tirages, orbites vides comprises
        phases[o] = ph:random() * TAU
    end
    return phases
end


local function calculerProbabilites(mu, sigma)                  -- Calcul probabilité du nombre de planètes.
    local poids = {}
    local sommePoids = 0

    for x = 1, 5 do
        local w = math.exp(-((x - mu)^2) / (2 * (sigma^2)))
        poids[x] = w
        sommePoids = sommePoids + w
    end

    local probabilites = {}
    for x = 1, 5 do
        probabilites[x] = poids[x] / sommePoids
    end

    return probabilites
end

local function genererTypePlanete(couleur, g)
    local proba  = registre.get_field("etoiles_type", couleur, "planet_gas_prob")
    local proba2 = registre.get_field("etoiles_type", couleur, "asteroides")
    if proba == nil then
        error("etoiles_type unknown: " .. tostring(couleur))
    end
    local r = g:random()                       -- un seul tirage
    if r < proba2 then
        return "asteroides"
    elseif r < proba2 + proba then
        return "geante"
    else
        return "tellurique"
    end
end

local function generer_orbites(x, couleur, g)
    -- Table de 5 positions, toutes à 0 au départ
    local orbits = {0, 0, 0, 0, 0}

    -- On crée une liste des indices disponibles
    local indices = {1, 2, 3, 4, 5}

    -- On mélange les indices (Fisher-Yates)
    for i = 5, 2, -1 do
        local j = g:random(i)
        indices[i], indices[j] = indices[j], indices[i]
    end

    -- On met le type voulu dans les X premières positions tirées au hasard
    for i = 1, x do
        orbits[indices[i]] = genererTypePlanete(couleur, g)
    end

    return orbits
end

local function generer_zones(orbits, humidite, g)
    local zones = {}
    local relief = {}
    for i = 1, #orbits do
        -- Mélange fait pour toutes les orbites : nombre de tirages constant
        local indices = {1, 2, 3, 4, 5}
        local t = 0
        if orbits[i] == "asteroides" then
            t = NB_ZONES+1
        else
            t = NB_ZONES
        end
        for k = t, 2, -1 do
            local j = g:random(k)
            indices[k], indices[j] = indices[j], indices[k]
        end

        if orbits[i] == "tellurique" then
            local proba = registre.get_field("orbital.base", orbits[i], "type")
            local z = {proba["sec"], proba["sec"], proba["sec"], proba["sec"]}
            for k = 1, humidite[i] - 1 do
                z[indices[k]] = proba["humide"]
            end
            zones[i] = z
        elseif orbits[i] == "geante" then
            local proba = registre.get_field("orbital.base", orbits[i], "type")
            zones[i] = {proba["surface1"], proba["surface2"], proba["profondeur1"], proba["profondeur2"]}
        elseif orbits[i] == "asteroides" then
            local proba = registre.get_field("orbital.base", orbits[i], "type")
            zones[i] = {proba["type_1"], proba["type_1"], proba["type_1"], proba["type_1"], proba["type_1"]}
        else
            zones[i] = {0,0,0,0,0}
        end
    end
    return zones
end

local function classe_de(base_id, taille)               -- classe de planète.
    local def = registre.get("orbital.base", base_id)   -- erreur si la base est inconnue : voulu
    local liste = def.classe_par_taille                 -- nil si absent : voulu
    return (liste and liste[taille]) or "defaut"
end


local function correspond(si, ctx)
    for critere, valeurs in pairs(si or {}) do
        local v = ctx[critere]
        assert(v ~= nil, "critère inconnu : " .. critere)
        local trouve = false
        for _, x in ipairs(valeurs) do
            if x == v then trouve = true break end
        end
        if not trouve then return false end
    end
    return true
end

local function choisir_liste(regles, ctx)
    for _, regle in ipairs(regles) do
        if correspond(regle.si, ctx) then return regle.choix end
    end
end

local function tirer_choix(choix, g)
    assert(type(choix) == "table" and #choix > 0,
        "liste de choix vide ou invalide")
    local poids_total = 0
    local liste = {}
    -- Préparation des poids
    for i, entree in ipairs(choix) do
        local id
        local poids
        if type(entree) == "string" then
            id = entree
            poids = 1
        elseif type(entree) == "table" then
            id = entree.id
            poids = entree.poids
            if poids == nil then poids = 1 end
        else
            error("entrée de choix invalide à l'index " .. i)
        end
        assert(type(id) == "string" and id ~= "",
            "identifiant de choix invalide à l'index " .. i)
        assert(type(poids) == "number"
            and poids >= 0
            and poids < math.huge
            and poids == poids,
            "poids invalide pour : " .. id)
        liste[i] = {
            id = id,
            poids = poids
        }
        poids_total = poids_total + poids
    end
    assert(poids_total > 0 and poids_total < math.huge,
        "somme des poids invalide")
    -- Tirage pondéré
    local jet = g:random() * poids_total
    local cumul = 0
    for _, entree in ipairs(liste) do
        cumul = cumul + entree.poids
        if jet < cumul then
            return entree.id
        end
    end
    -- Sécurité contre les erreurs d'arrondi
    for i = #liste, 1, -1 do
        if liste[i].poids > 0 then
            return liste[i].id
        end
    end
    error("impossible de tirer un choix")
end


local function generer_zones_aspect(zones, orbits, taille, temperatures, g)
    local aspects = {}
    local t = 0
    for i = 1, 5 do
        if orbits[i] ~= 0 then
            local ctx = {
                classe      = classe_de(orbits[i], taille[i]),
                taille      = taille[i],
                temperature = temperatures[i],   -- 1 = froid, 5 = chaud
            }
            aspects[i] = {}
                if orbits[i] == "asteroides" then
                    t = NB_ZONES+1
                else
                    t = NB_ZONES
                end
            for j = 1, t do
                local regles = registre.get_field("orbital.zone", zones[i][j], "aspects")
                local liste = choisir_liste(regles, ctx)
                assert(liste, "pas d'aspects pour " .. zones[i][j] .. " / " .. ctx.classe)
                -- aspects[i][j] = liste[g:random(1, #liste)]
                aspects[i][j] = tirer_choix(liste, g)
            end
        else
            aspects[i] = {0,0,0,0,0}
        end
    end
    return aspects
end

local function generer_zones_glaciation(zones, orbits, temperatures, g)
    local glaciation = {}
    for i = 1, 5 do
         glaciation[i] = {0,0,0,0,0}
        if orbits[i] == "tellurique" then
            for j = 1, NB_ZONES do
                if zones[i][j] == "eau" then
                    local chance_glace = registre.get_field("orbital.zone.glaciation", "banquise", "chance")
                    local k = g:random(1, 10)
                    -- print (k,chance_glace[temperatures[i]])
                    if k <= chance_glace[temperatures[i]] then
                        glaciation[i][j] = "banquise"
                    end
                end
            end
        end
    end
    return glaciation
end


local function placer_orbitals(couleur, rng_nb, rng_types, rng_ph, rng_temp, rng_eau, rng_taille, rng_zones, rng_aspects, rng_traits, rng_glaciation)
    local mu = registre.get_field("etoiles_type", couleur, "nbplanets_pic")
    local sigma = registre.get_field("etoiles_type", couleur, "nbplanets_disp")
    if not mu or not sigma then error("etoiles_type unknown: " .. tostring(couleur)) end
    if sigma <= 0 then error("nbplanets_disp invalide pour: " .. tostring(couleur)) end

    local probs = calculerProbabilites(mu, sigma)
    local jet = rng_nb:random()
    local cumul = 0.0
    local choix = 5  -- repli en cas d'arrondi

    for x = 1, 5 do
        cumul = cumul + probs[x]
        if jet <= cumul then
            choix = x
            break
        end
    end
    local orbites           = generer_orbites(choix, couleur, rng_types)
    local phases            = generer_phases(rng_ph)
    local temperatures      = generer_temperatures(couleur, rng_temp)
    local humidite          = generer_humidite(rng_eau)
    local taille            = generer_taille(rng_taille)
    local zones             = generer_zones(orbites, humidite, rng_zones)
    local aspects           = generer_zones_aspect(zones, orbites, taille,temperatures, rng_aspects)
    local traits            = {1,2,3,4,5}
    local glaciation        = generer_zones_glaciation(zones, orbites, temperatures, rng_glaciation)

    return orbites, phases, temperatures, humidite, taille, zones, aspects, traits, glaciation
end



return {
    placer_orbitals = placer_orbitals
}
