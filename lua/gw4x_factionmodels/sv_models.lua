local FM = GW4X.FactionModels
local enabled = CreateConVar("gw4x_factionmodels_enable", "1", { FCVAR_ARCHIVE, FCVAR_REPLICATED }, "Use GW4X faction player models and viewmodel hands.")
local states = setmetatable({}, { __mode = "k" })
-- Keep reserved variants in the package, but distribute only the exact model
-- pairs selected for this map. Shared textures/arms are requested once.
local distributed = {}
for faction in pairs(FM.Defaults) do
 for _, role in ipairs({"normal", "sniper", "riot"}) do
    local _, record = FM.Resolve(faction, nil, role)
    for _, component in ipairs({ "model", "arms" }) do
        if FM.Available(record, component) then
            for _, path in ipairs(record[component .. "Required"]) do
                if not distributed[path] then resource.AddFile(path) distributed[path] = true end
            end
        end
    end
 end
end

local function stateFor(ply)
    local state = states[ply]
    if not state then state = {} states[ply] = state end
    local current = ply:GetModel()
    if not FM.CustomPaths[current] and FM.ValidModel(current) then
        state.fallback = current
        state.fallbackSkin = ply:GetSkin()
        local groups = {}
        for index = 0, ply:GetNumBodyGroups() - 1 do
            local value = math.Clamp(ply:GetBodygroup(index), 0, 35)
            groups[#groups + 1] = string.sub("0123456789abcdefghijklmnopqrstuvwxyz", value + 1, value + 1)
        end
        state.fallbackBody = table.concat(groups)
    elseif not state.fallback then
        state.fallback = FM.FallbackModel(player_manager.TranslatePlayerModel(ply:GetInfo("cl_playermodel")))
    end
    state.fallback = FM.FallbackModel(state.fallback)
    return state
end

function FM.Apply(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return false end
    local state = stateFor(ply)
    -- Pending class/faction edits must not replace the soldier who just died.
    if not ply:Alive() and state.lifeAppearance then
        return FM.ApplyLook(ply, state.deathAppearance or state.lifeAppearance)
    end
    local faction = ply:GetNW2String("CoDHUD_Faction", "")
    local role, _, family = FM.ClassAppearance(ply.GW4XAppliedLoadout)
    local variant, record = FM.Resolve(faction, nil, role)
    if not enabled:GetBool() then variant, record = nil, nil end
    local previouslyControlled = state.controlHands
    local body = record and FM.Available(record, "model") and record.model or state.fallback
    local hands = record and FM.Available(record, "arms")
        and { model = record.arms, skin = 0, body = "00000000" } or FM.HandsForModel(body)
    if not record and not previouslyControlled then hands = nil end

    ply:SetNW2String("GW4X_FallbackModel", state.fallback or "")
    ply:SetNW2Int("GW4X_FallbackSkin", state.fallbackSkin or 0)
    ply:SetNW2String("GW4X_FallbackBody", state.fallbackBody or "00000000")
    ply:SetNW2String("GW4X_FactionVariant", record and variant or "")
    ply:SetNW2String("GW4X_FactionModel", record and body or "")
    ply:SetNW2String("GW4X_FactionArms", record and hands and hands.model or "")
    state.hands = hands
    state.controlHands = record ~= nil

    local modelChanged = body and ply:GetModel() ~= body
    local skin = ply:GetSkin()
    if modelChanged then
        if not FM.SetModel(ply, body) then return false end
        -- Reset selectors only when changing a faction-owned model. Preserve the
        -- gamemode's existing appearance when already using its valid fallback.
        local fallback = body == state.fallback
        ply:SetSkin(fallback and (state.fallbackSkin or skin) or skin)
        ply:SetBodyGroups(fallback and state.fallbackBody or "0000000000000000")
    end
    if record and body == record.model then
        local reroll = modelChanged or state.appearanceModel ~= body or state.reroll
        local metadata, limits = ply:GetBodyGroups(), {}
        for _, group in ipairs(metadata)do limits[FM.GroupKey(group.name)]=math.max(0,group.num-1)end
        local appearance=FM.BuildAppearance(variant,family,not reroll and state.appearance or nil,
            limits,ply:GetSkin(),ply:SkinCount()-1)
        if ply:GetSkin()~=appearance.skin then ply:SetSkin(appearance.skin)end
        for _, group in ipairs(metadata)do
            local value=appearance.groups[FM.GroupKey(group.name)] or 0
            if ply:GetBodygroup(group.id)~=value then ply:SetBodygroup(group.id,value)end
        end
        state.appearance=appearance
        state.appearanceModel, state.reroll = body, nil
        local groups = {}
        for index = 0, ply:GetNumBodyGroups() - 1 do
            local value = math.Clamp(ply:GetBodygroup(index), 0, 35)
            groups[#groups+1] = string.sub("0123456789abcdefghijklmnopqrstuvwxyz", value+1, value+1)
        end
        ply:SetNW2String("GW4X_FactionBody", table.concat(groups))
        ply:SetNW2Int("GW4X_FactionSkin", ply:GetSkin())
    end
    state.applied = record and body or nil
    state.lifeAppearance = record and FM.CaptureLook(ply, state) or nil
    if hands then
        local entity = ply:GetHands()
        if not IsValid(entity) then ply:SetupHands() entity = ply:GetHands() end
        FM.SetHands(entity, hands)
    end
    hook.Run("GW4XFactionModelApplied", ply, faction, variant, body, hands and hands.model)
    return body ~= nil
end

hook.Add("PlayerSetHandsModel", "GW4X.FactionModels.Hands", function(ply, entity)
    local state = states[ply]
    if state and state.controlHands and FM.SetHands(entity, state.hands) then return true end
end)

local function applyAfterSpawn(ply)
    -- Base/Sandbox select their player model during PlayerSpawn. Apply after
    -- that finishes, without replacing the gamemode's spawn/loadout hooks.
    timer.Simple(0, function() if IsValid(ply) and ply:Alive() then FM.Apply(ply) end end)
end
hook.Add("PlayerSpawn", "GW4X.FactionModels.Spawn", function(ply)
    local state = stateFor(ply)
    state.reroll, state.deathAppearance = true, nil
    applyAfterSpawn(ply)
end)
hook.Add("GW4XFactionChanged", "GW4X.FactionModels.Change", applyAfterSpawn)
hook.Add("GW4XLoadoutApplied", "GW4X.FactionModels.Class", function(ply) FM.Apply(ply) end)
-- Sandbox also invokes this when a player changes their spawnmenu model.
-- Reapply after its own setter so the faction remains authoritative.
hook.Add("PlayerSetModel", "GW4X.FactionModels.Ownership", function(ply)
    local role = FM.ClassAppearance(ply.GW4XAppliedLoadout)
    local _, record = FM.Resolve(ply:GetNW2String("CoDHUD_Faction", ""), nil, role)
    if enabled:GetBool() and record and FM.Available(record, "model") and FM.Apply(ply) then
        return true -- Stop the base selector from replacing this actual server model.
    end
    applyAfterSpawn(ply)
end)

hook.Add("DoPlayerDeath", "GW4X.FactionModels.DeathSnapshot", function(ply)
    local state = states[ply]
    if not state or not state.lifeAppearance then return end
    state.deathAppearance = state.lifeAppearance
    -- The base gamemode creates its ragdoll immediately after this hook.
    FM.ApplyLook(ply, state.deathAppearance)
end)
local function preserveCorpse(ply, ragdoll)
    if not IsValid(ply) or not ply:IsPlayer() or not IsValid(ragdoll) then return end
    local state = states[ply]
    local look = state and (state.deathAppearance or state.lifeAppearance)
    if not look then return end
    FM.ApplyLook(ragdoll, look)
    FM.WriteCorpseLook(ragdoll, look)
end
hook.Add("CreateEntityRagdoll", "GW4X.FactionModels.ServerCorpse", preserveCorpse)
hook.Add("PlayerDeath", "GW4X.FactionModels.PlayerCorpse", function(ply)
    local ragdoll = ply:GetRagdollEntity()
    if IsValid(ragdoll) then preserveCorpse(ply, ragdoll) end
end)
hook.Add("PlayerDisconnected", "GW4X.FactionModels.Cleanup", function(ply) states[ply] = nil end)
cvars.AddChangeCallback("gw4x_factionmodels_enable", function()
    for _, ply in ipairs(player.GetAll()) do applyAfterSpawn(ply) end
end, "GW4X.FactionModels.Enabled")
