local FM = GW4X.FactionModels
local availability, modelValidity = {}, {}
-- Keep GW4X's own assignments authoritative even when a model selector replaces
-- Player:SetModel. This changes no global metatable or selector preference.
local entityMeta = FindMetaTable and FindMetaTable("Entity")
FM.EngineSetModel = FM.EngineSetModel or (BlackAutumnPM and BlackAutumnPM.SetModel)
    or (entityMeta and entityMeta.SetModel)
function FM.SetModel(entity, model)
    if FM.EngineSetModel then FM.EngineSetModel(entity, model) else entity:SetModel(model) end
    return entity:GetModel() == model
end
FM.CustomPaths = {}
for _, record in pairs(FM.Variants) do
    FM.CustomPaths[record.model] = { record = record, component = "model" }
    FM.CustomPaths[record.arms] = { record = record, component = "arms" }
end

function FM.ValidModel(path)
    if not isstring(path) or not string.StartWith(path, "models/") or not string.EndsWith(path, ".mdl") then return false end
    local cached = modelValidity[path]
    if cached and (cached.ok or RealTime() < cached.retryAt) then return cached.ok end
    local ok = file.Exists(path, "GAME") and util.IsValidModel(path) or false
    modelValidity[path] = { ok = ok, retryAt = RealTime() + 5 }
    return ok
end

-- Check the selected component, including its mesh and material dependencies.
-- Successful checks are cached; missing assets may become available after a mount.
function FM.Available(record, component)
    if not record then return false end
    local path = record[component]
    local cached = path and availability[path]
    if cached and (cached.ok or RealTime() < cached.retryAt) then return cached.ok end
    local ok = FM.ValidModel(path)
    if ok then
        for _, required in ipairs(record[component .. "Required"] or {}) do
            if not file.Exists(required, "GAME") then ok = false break end
        end
    end
    if path then availability[path] = { ok = ok, retryAt = RealTime() + 5 } end
    return ok
end

function FM.CanUse(path)
    local custom = FM.CustomPaths[path]
    if custom then return FM.Available(custom.record, custom.component) end
    return FM.ValidModel(path)
end

function FM.ClearAvailability()
    availability, modelValidity = {}, {}
end

function FM.FallbackModel(preferred)
    -- A broken custom faction model must never become another model's fallback.
    if not FM.CustomPaths[preferred] and FM.ValidModel(preferred) then return preferred end
    if FM.ValidModel(FM.StockModel) then return FM.StockModel end
end

function FM.HandsForModel(model)
    local name = player_manager.TranslateToPlayerModelName(model or "")
    local info = name and player_manager.TranslatePlayerHands(name)
    if info and FM.CanUse(info.model) then
        return { model = info.model, skin = tonumber(info.skin) or 0, body = info.body or "00000000" }
    end
    if FM.ValidModel(FM.StockArms) then
        return { model = FM.StockArms, skin = 0, body = "00000000" }
    end
end

function FM.SetHands(entity, info)
    if not IsValid(entity) or not info or not FM.CanUse(info.model) then return false end
    if entity:GetModel() ~= info.model then FM.SetModel(entity, info.model) end
    local skin, body = info.skin or 0, info.body or "00000000"
    if entity:GetSkin() ~= skin then entity:SetSkin(skin) end
    for index = 1, #body do
        local value = tonumber(string.sub(body, index, index), 36) or 0
        if entity:GetBodygroup(index - 1) ~= value then entity:SetBodyGroups(body) break end
    end
    return true
end

function FM.CaptureLook(entity, fallback)
    local groups = {}
    for index = 0, entity:GetNumBodyGroups() - 1 do
        local value = math.Clamp(entity:GetBodygroup(index), 0, 35)
        groups[#groups + 1] = string.sub("0123456789abcdefghijklmnopqrstuvwxyz", value + 1, value + 1)
    end
    fallback = fallback or {}
    return { model = entity:GetModel(), skin = entity:GetSkin(), body = table.concat(groups),
        fallbackModel = fallback.fallback, fallbackSkin = fallback.fallbackSkin or 0,
        fallbackBody = fallback.fallbackBody or "00000000" }
end

function FM.ApplyLook(entity, look)
    if not IsValid(entity) or not look then return false end
    local model = FM.CanUse(look.model) and look.model or FM.FallbackModel(look.fallbackModel)
    if not model then return false end
    if entity:GetModel() ~= model and not FM.SetModel(entity, model) then return false end
    local skin, body = look.skin, look.body
    if model ~= look.model then
        local preferred = model == look.fallbackModel
        skin, body = preferred and look.fallbackSkin or 0, preferred and look.fallbackBody or "00000000"
    end
    if entity:GetSkin() ~= skin then entity:SetSkin(skin or 0) end
    for index = 1, #(body or "") do
        if entity:GetBodygroup(index - 1) ~= (tonumber(string.sub(body, index, index), 36) or 0) then
            entity:SetBodyGroups(body) break
        end
    end
    return true
end

function FM.WriteCorpseLook(ragdoll, look)
    ragdoll:SetNW2Int("GW4X_CorpseSkin", look.skin)
    ragdoll:SetNW2String("GW4X_CorpseBody", look.body)
    ragdoll:SetNW2String("GW4X_CorpseFallback", look.fallbackModel or "")
    ragdoll:SetNW2Int("GW4X_CorpseFallbackSkin", look.fallbackSkin)
    ragdoll:SetNW2String("GW4X_CorpseFallbackBody", look.fallbackBody)
    ragdoll:SetNW2String("GW4X_CorpseModel", look.model)
end
function FM.ReadCorpseLook(ragdoll)
    local model = ragdoll:GetNW2String("GW4X_CorpseModel", "")
    if model == "" then return end
    return {model = model, skin = ragdoll:GetNW2Int("GW4X_CorpseSkin", 0),
        body = ragdoll:GetNW2String("GW4X_CorpseBody", "00000000"),
        fallbackModel = ragdoll:GetNW2String("GW4X_CorpseFallback", ""),
        fallbackSkin = ragdoll:GetNW2Int("GW4X_CorpseFallbackSkin", 0),
        fallbackBody = ragdoll:GetNW2String("GW4X_CorpseFallbackBody", "00000000")}
end

-- util.IsValidModel returns false clientside for models not precached by the
-- server. Ensure the built-in safety pair is registered even on a full server.
if SERVER then FM.ValidModel(FM.StockModel) FM.ValidModel(FM.StockArms) end

-- Register independent names; original source-addon NPC hooks are not included.
for id, record in pairs(FM.Variants) do
    if FM.Available(record, "model") then
        local name = "GW4X " .. id
        player_manager.AddValidModel(name, record.model)
        if FM.Available(record, "arms") then
            player_manager.AddValidHands(name, record.arms, 0, "00000000")
        end
    end
end
hook.Add("OnReloaded", "GW4X.FactionModels.ClearAvailability", FM.ClearAvailability)
