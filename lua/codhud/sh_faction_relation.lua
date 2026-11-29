-- One authoritative friend-or-foe rule for HUD markers, voices and killcams.
CoDHUD = CoDHUD or {}
CoDHUD.Factions = CoDHUD.Factions or {}
local F = CoDHUD.Factions
F.SelectionConVar = "gw4x_faction_selection"
F.SelectionChoices = {
    {id = "arab", label = "OpFor"},
    {id = "militia", label = "Militia"},
    {id = "ussr", label = "Spetsnaz"},
    {id = "taskforce141", label = "Task Force 141"},
    {id = "rangers", label = "Army Rangers"},
    {id = "seals", label = "Navy SEALs"}
}
local factionBits = {}
for index, choice in ipairs(F.SelectionChoices) do
    choice.flag = bit.lshift(1, index - 1)
    factionBits[choice.id] = choice.flag
end
F.SelectionMax = 2^#F.SelectionChoices - 1
CreateConVar(F.SelectionConVar, "0", {FCVAR_ARCHIVE, FCVAR_REPLICATED},
    "GW4X factions available next round (0 = automatic).", 0, F.SelectionMax)

function F.SelectionMask()
    return GetConVar(F.SelectionConVar):GetInt()
end

function F.IsSelectedFaction(id, mask)
    return mask == 0 or bit.band(mask, factionBits[id] or 0) ~= 0
end

function F.MatchFaction(ply, default)
    if ply:Team() ~= TEAM_SPECTATOR then return ply:GetNW2String("CoDHUD_Faction", default or "") end
    local stats = CoDHUD.MatchStats
    if stats.Kills(ply) == 0 and stats.Deaths(ply) == 0 then return "" end
    return ply:GetNW2String("GW4X_SpectatorFaction", "")
end

function F.Relation(observer, target)
    if not IsValid(observer) or not IsValid(target) then return "unknown" end
    if observer == target then return "friendly" end
    if observer:IsPlayer() and observer:Team() == TEAM_SPECTATOR
        or target:IsPlayer() and target:Team() == TEAM_SPECTATOR then return "unknown" end
    local mode = SERVER and CoDHUD_ActiveGamemode or CoDHUD_ActiveGamemodeCL
    if mode == "dm" then return "enemy" end
    local a = observer:GetNW2String("CoDHUD_Faction", "")
    local b = target:GetNW2String("CoDHUD_Faction", "")
    if a ~= "" and b ~= "" then return a == b and "friendly" or "enemy" end
    -- Missing faction metadata is not evidence that another player is hostile.
    if SERVER and target:IsNPC() and target.Disposition then
        local disposition = target:Disposition(observer)
        if disposition == D_LI or disposition == D_NU then return "friendly" end
        if disposition == D_HT then return "enemy" end
    end
    return "unknown"
end
