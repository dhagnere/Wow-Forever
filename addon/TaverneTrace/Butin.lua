-- TaverneTrace - relevé du butin des donjons et des raids
-- À chaque corps (ou coffre) fouillé dans une instance, note la créature, les objets verts et mieux
-- (et les objets de quête) qu'elle donnait, et le nombre de victoires. Rien n'est envoyé : « /trace butin »
-- affiche un texte à copier dans la page /admin/butin du site, qui calcule les chances relevées.

local ADDON, TT = ...

local FORMAT = "TTB1"

-- Corps déjà comptés pendant la session (un corps rouvert ne compte qu'une fois)
local ouverts = {}

local function base()
    local db = TT.db
    if not db then return nil end
    db.butin = db.butin or {}
    db.butin.creatures = db.butin.creatures or {}
    if db.butin.actif == nil then db.butin.actif = true end
    -- série : le site remplace les chiffres d'une même série à chaque import, et additionne les séries
    if not db.butin.serie then db.butin.serie = ("%d-%d"):format(time and time() or 0, math.random(100000, 999999)) end
    return db.butin
end

-- Instance en cours (donjon ou raid) : identifiant de la carte, nom, difficulté
local function Instance()
    if not GetInstanceInfo then return nil end
    local nom, genre, difficulte, _, _, _, _, carte = GetInstanceInfo()
    if genre ~= "party" and genre ~= "raid" then return nil end
    return { carte = tonumber(carte), nom = nom, genre = genre, difficulte = tonumber(difficulte) }
end

-- « Creature-0-1-2-3-12118-0000… » → "12118" ; un coffre (GameObject) → "g179703"
local function Cle(guid)
    if type(guid) ~= "string" then return nil end
    local genre, _, _, _, _, id = strsplit("-", guid)
    id = tonumber(id)
    if not id then return nil end
    if genre == "Creature" or genre == "Vehicle" then return tostring(id) end
    if genre == "GameObject" then return "g" .. id end
    return nil
end

-- Nom de la créature si elle est encore ciblée ou survolée
local function NomDe(guid)
    for _, unite in ipairs({ "target", "mouseover", "focus" }) do
        if UnitGUID and UnitGUID(unite) == guid then return UnitName(unite) end
    end
    return nil
end

local function NumeroObjet(lien)
    return lien and tonumber(lien:match("item:(%d+)")) or nil
end

-- Sources d'un emplacement de butin : { guid, guid… } (plusieurs corps fouillés d'un coup)
local function Sources(slot)
    if not GetLootSourceInfo then return {} end
    local brut = { GetLootSourceInfo(slot) }
    local liste = {}
    for i = 1, #brut, 2 do
        if type(brut[i]) == "string" then liste[#liste + 1] = brut[i] end
    end
    return liste
end

function TT:NoterButin()
    local b = base()
    if not b or not b.actif then return end
    local inst = Instance()
    if not inst then return end
    local nombre = GetNumLootItems and GetNumLootItems() or 0
    -- objets de chaque corps ouvert pour la première fois
    local parCorps, noms = {}, {}
    for slot = 1, nombre do
        local lien = GetLootSlotLink and GetLootSlotLink(slot)
        local _, nomObjet, _, _, qualite, _, deQuete = GetLootSlotInfo(slot)
        local id = NumeroObjet(lien)
        for _, guid in ipairs(Sources(slot)) do
            if not ouverts[guid] then
                parCorps[guid] = parCorps[guid] or {}
                if id and ((tonumber(qualite) or 0) >= 2 or deQuete) then
                    parCorps[guid][id] = { n = nomObjet, q = tonumber(qualite) or 0 }
                end
            end
        end
    end
    for guid, objets in pairs(parCorps) do
        local cle = Cle(guid)
        if cle then
            ouverts[guid] = true
            local c = b.creatures[cle]
            if not c then
                c = { victoires = 0, objets = {} }
                b.creatures[cle] = c
            end
            c.carte, c.instance = inst.carte, inst.nom
            c.n = c.n or NomDe(guid)
            c.victoires = (c.victoires or 0) + 1
            c.vu = time and time() or nil
            for id, o in pairs(objets) do
                local x = c.objets[id] or { vus = 0 }
                x.n, x.q = o.n or x.n, o.q or x.q
                x.vus = (x.vus or 0) + 1
                c.objets[id] = x
            end
            if next(objets) then noms[#noms + 1] = c.n or cle end
        end
    end
    return noms
end

-- Un nom ne doit pas casser le format (une ligne, champs séparés par « | »)
local function propre(s)
    return (tostring(s or ""):gsub("[|\r\n]", "/"))
end

function TT:TexteButin()
    local b = base()
    if not b then return nil, 0 end
    local lignes = { FORMAT, "v|" .. propre(TT.version), "s|" .. propre(b.serie) }
    local cles = {}
    for cle in pairs(b.creatures) do cles[#cles + 1] = cle end
    table.sort(cles)
    local total = 0
    for _, cle in ipairs(cles) do
        local c = b.creatures[cle]
        lignes[#lignes + 1] = table.concat({ "c", cle, c.carte or "", propre(c.instance), propre(c.n), c.victoires or 0 }, "|")
        local ids = {}
        for id in pairs(c.objets or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local o = c.objets[id]
            lignes[#lignes + 1] = table.concat({ "o", cle, id, o.vus or 0, o.q or 0, propre(o.n) }, "|")
        end
        total = total + 1
    end
    lignes[#lignes + 1] = "fin|" .. total
    return table.concat(lignes, "\n"), total
end

function TT:Butin(arg)
    local b = base()
    if not b then return end
    arg = (arg or ""):lower()
    if arg == "off" or arg == "arret" or arg == "arrêt" then
        b.actif = false
        self:Print("Relevé du butin : arrêté.")
    elseif arg == "on" or arg == "marche" then
        b.actif = true
        self:Print("Relevé du butin : en marche dans les donjons et les raids.")
    elseif arg == "oublier" or arg == "vider" then
        b.creatures = {}
        b.serie = nil
        base()
        self:Print("Relevé du butin vidé : le prochain relevé formera une nouvelle série sur le site.")
    else
        local texte, total = self:TexteButin()
        if total == 0 then
            self:Print("Aucun butin relevé pour l'instant : fouille les corps des boss dans un donjon ou un raid.")
            return
        end
        if self.ShowTextWindow then
            self:ShowTextWindow(("Butin relevé — %d créatures"):format(total), texte,
                "Copie tout (Ctrl+A, Ctrl+C), puis colle-le dans la page Butin relevé de l'administration du site.")
        else
            self:Print("Fenêtre d'export indisponible.")
        end
    end
end

local frame = CreateFrame("Frame")
TT.butinFrame = frame
pcall(frame.RegisterEvent, frame, "LOOT_OPENED")
frame:SetScript("OnEvent", TT.Protege("Butin", function(_, event)
    if event ~= "LOOT_OPENED" then return end
    local ok, noms = pcall(TT.NoterButin, TT)
    if ok and noms and #noms > 0 and TT.db and TT.db.messages ~= false then
        TT:Print("Butin relevé : " .. table.concat(noms, ", ") .. ".")
    end
end))
