-- main.lua
love.math.setRandomSeed(os.time())


-- Librairies
local textureAtlas          =            require("libs.TA")                                        -- Librairie atlas
local json                  =            require("libs.dkjson.dkjson")                             -- Librairie json
local registre              =            require("core.registre")                                  -- Création du registre
local mods                  =            require("core.mods")                                      -- Chargement des mods
local i18n                  =            require("core.i18n")                                      -- Chargement des langues
local screen                =            require("affichage.ecran")                                -- Chargement du module de gestion de la résolution.
local entrees               =            require("ui.entrees")                                     -- Chargement du module d'interception des entrées (souris, clavier)
local events                =            require("core.events")                                    -- Chargement du module de gestion des évènements
local couches               =            require("core.couches")                                   -- Chargement du système de couches/layers/pile pour les évents sur éléments visuels.

local polices               =            require("core.polices")

local generation_galaxie    =            require("sim.creation_partie.generation_galaxie")         -- generation at start of : The galxy at large.

local hello                 =            require("ui.panneaux.hello")                              -- Chargement du panneau "Hello"
local fond                  =            require("ui.fond")                                        -- s'enregistre dans couches
local etoiles               =            require("ui.etoiles")                                     -- Chargement des étoiles
local hud                   =            require("ui.hud")                                         -- Chargement du HUD

local panneau_empire        =            require("ui.panneaux.empire")
local panneau_diplomatie    =            require("ui.panneaux.diplomatie")
local panneau_science       =            require("ui.panneaux.science")
local panneau_economie      =            require("ui.panneaux.economie")
local panneau_reglages      =            require("ui.panneaux.reglages")
local panneau_etoile        =            require("ui.panneaux.etoile")
local panneau_planete       =            require("ui.panneaux.planete")
local panneau               =            require("ui.widgets.panneau")
local cam                   =            require("core.camera_monde")

setmetatable(_G, {
    __newindex = function(_, k) error("écriture d'une globale : " .. tostring(k), 2) end,
    __index    = function(_, k) error("lecture d'une globale inconnue : " .. tostring(k), 2) end,
})

-- local appel_tour =            require("core.appel_tour")                             -- Module demandant et recevant l'event de tour.


local function printTable(t, indent)         -- fonction de débug pour lire une table renvoyée par le registre
    indent = indent or ""
    for k, v in pairs(t) do
        if type(v) == "table" then
            print(indent .. tostring(k) .. " : {")
            printTable(v, indent .. "  ") -- Appel récursif pour la sous-table
            print(indent .. "}")
        else
            print(indent .. tostring(k) .. " = " .. tostring(v))
        end
    end
end
   -- x = registre.list("jeu_galaxie_etoiles")
   -- printTable( x )

function love.load()

-- local r, g, b, a = love.math.colorFromBytes(255, 221, 164)
-- print(r, g, b, a)          -- affiche les valeurs 0-1


    -- mods.charger_defaut()                                                   -- lit, fusionne, vérifie les références, remplit le registre
    -- mods.charger({ "defaut", "test" })

    mods.charger({ "defaut" })
    polices.charger()


    -- Temporaire. À placer dans les mods, puis utilisation via le registre.



    i18n.definir("fr")                                                         -- une fois, au démarrage
    screen.load()
    hud.init()                                                                 -- Lit le registre et crée les boutons du hud..
    panneau.init()                                                             -- Même chose, pour les boutons des panneaux.
    events.emit("resize", screen.bounds())                                     -- placement initial des panneaux


    local preset        = registre.get("galaxy_defaults",   "standard")
    local taille        = registre.get("galaxy_size",       preset.map_size)
    local form          = registre.get("galaxy_form",       preset.map_form)
    local density       = registre.get("galaxy_density",    preset.map_density)
    generation_galaxie.generer({ map_X = taille.map_X, map_Y = taille.map_Y, map_form = form.id, densite = density.density })

    -- local reponse = i18n.tc("table", "id")
    -- => Renvoit le nom à afficher de l'entrée "id" de la catégorie "table"

    -- local reponse = registre.get("table", "entree")
    -- => Renvoit une table constituée des champs de l'entrée "id" = "entree" de la catégorie "table"

    -- local reponse = registre.get_field("table", "id", "champs")
    -- => renvoit la valeur du champs "champs", de l'entrée "id", de la catégorie "table".

    -- Utilisation :

    -- local reponse = i18n.tc("galaxy_form", "double_anneau")
    -- print (reponse)

    -- local r = registre.get("galaxy_defaults", "standard")
    -- print(r.map_size, r.map_form, r.source)

    -- local preset  = registre.get("galaxy_defaults", "standard")
    -- local densite = registre.get_field("galaxy_density", preset.map_density, "density")
    -- print(densite)   -- 1 (ou la valeur imposée par un mod)

    -- local preset  = registre.get("galaxy_defaults", "standard")
    -- local taille  = registre.get("galaxy_size",    preset.map_size)
    -- print(taille.map_X, taille.map_Y)


end

function love.update(dt)
  events.emit("update", dt)
end


function love.draw()
  screen.begin()
  couches.draw()
  screen.finish()

end

function love.resize()
  screen.resize()
  events.emit("resize", screen.bounds())
end

events.on("keypressed", function(key)
  if key == "h" then
    if hello.is_open() then hello.close() else hello.open() end
  end
end)




-- reglages.seuil_etiquette = 1.1 ^ niveau * 0.999
