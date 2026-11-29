if SERVER then AddCSLuaFile() end

local L = GW4X.Loadouts
local READY, SIDEARM = "GW4X_FinalStandReady", "GW4X_FinalStandSidearm"

hook.Add("StartCommand", "GW4X.FinalStand.Input", function(ply, cmd)
    if not ply:GetNW2Bool("IW4LastStand", false) then return end
    cmd:RemoveKey(IN_JUMP)
    local drawing = CurTime() < ply:GetNW2Float(READY, 0)
    if drawing then cmd:ClearMovement() end
    if drawing or ply:GetActiveWeapon() ~= ply:GetNW2Entity(SIDEARM) then
        cmd:RemoveKey(IN_ATTACK)
        cmd:RemoveKey(IN_ATTACK2)
        cmd:RemoveKey(IN_RELOAD)
    end
end)

hook.Add("PlayerSwitchWeapon", "GW4X.FinalStand.Sidearm", function(ply, _, weapon)
    if ply:GetNW2Bool("IW4LastStand", false) and weapon ~= ply:GetNW2Entity(SIDEARM) then return true end
end)

if CLIENT then return end

local RECOVERY_TIME = 20
L.ActiveFinalStands = L.ActiveFinalStands or setmetatable({}, {__mode = "k"})
local active = L.ActiveFinalStands
local oldArmor = GetConVar("player_old_armor")

local function carriedPistol(ply, weapon)
    if IsValid(weapon) and weapon:GetOwner() == ply
        and L.GetWeaponFamily(weapon:GetClass()) == "handguns" then return weapon end
end

local function getSidearm(ply, current)
    local record = ply.GW4XAppliedLoadout
    local pistol = carriedPistol(ply, current)
        or record and carriedPistol(ply, ply:GetWeapon(record.secondary or ""))
    if pistol then return pistol end
    for _, weapon in ipairs(ply:GetWeapons()) do
        pistol = carriedPistol(ply, weapon)
        if pistol then return pistol end
    end
    local droppable = ply.IW4LastDroppable
    local overrides = L.WeaponOverrides or {}
    for _, class in ipairs({"mg_usp", "weapon_pistol"}) do
        if overrides[class] == false or class == "mg_usp" and not weapons.GetStored(class) then continue end
        ply:SetSuppressPickupNotices(true)
        pistol = ply:Give(class, true)
        ply:SetSuppressPickupNotices(false)
        if IsValid(pistol) then
            pistol.GW4XFinalStandTemporary = true
            pistol:SetClip1(math.max(1, pistol:GetMaxClip1()))
            ply.IW4LastDroppable = droppable
            return pistol
        end
    end
end

local function selectImmediately(ply, weapon)
    if ply:GetActiveWeapon() == weapon then return end
    ply:SetActiveWeapon(NULL)
    ply:SelectWeapon(weapon:GetClass())
end

local function finish(ply, restore, recovered)
    local state = active[ply]
    active[ply] = nil
    if not state or not IsValid(ply) then return end
    ply:SetNW2Bool("IW4LastStand", false)
    ply:SetNW2Float(READY, 0)
    ply:SetNW2Entity(SIDEARM, NULL)
    if ply:GetNW2String("GW4X_Deathstreak", "") == "final_stand" then
        ply:SetNW2String("GW4X_Deathstreak", "")
        ply:SetNW2Float("GW4X_DeathstreakUntil", 0)
    end
    if restore and ply:Alive() then
        IW4.Anim.EndLastStand(ply)
        if recovered then ply:SetHealth(ply:GetMaxHealth()) end
        local previous = state.previous
        if IsValid(previous) and previous:GetOwner() == ply then selectImmediately(ply, previous) end
    end
    if IsValid(state.pistol) and state.pistol.GW4XFinalStandTemporary then state.pistol:Remove() end
end

function L.TryFinalStand(ply, damage)
    if not ply:IsPlayer() or not ply:Alive() or active[ply] or CoDHUD_RoundStarting or CoDHUD_RoundEnding
        or ply:GetNW2String("GW4X_Deathstreak", "") ~= "final_stand" or ply:HasGodMode()
        or not IW4 or not IW4.ShouldSimulate(ply) or ply:GetMoveType() ~= MOVETYPE_WALK then return end
    if not damage:IsBulletDamage() or damage:IsExplosionDamage() or ply:LastHitGroup() == HITGROUP_HEAD
        or GW4X.Rules and GW4X.Rules.Value("headshots") == 1 then return end
    local attacker = damage:GetAttacker()
    if attacker == ply or not IsValid(attacker) or (attacker:IsPlayer() or attacker:IsNPC() or attacker:IsNextBot())
        and CoDHUD.Factions.Relation(attacker, ply) ~= "enemy" then return end

    local remaining = ply:Health()
    local amount, armor = damage:GetDamage(), ply:Armor()
    if armor > 0 then
        local bonus = oldArmor and oldArmor:GetBool() and 2 or 1
        amount = math.max(amount * .2, amount - armor * bonus)
    end
    if amount < remaining then return end

    local previous = ply:GetActiveWeapon()
    local temporary = ply.GW4XEquipmentSession or ply.GW4XQuickKnife
    if temporary then previous = temporary.previous end
    local pistol = getSidearm(ply, previous)
    if not IsValid(pistol) then return end

    if GW4X.LoadoutActions then GW4X.LoadoutActions.Cancel(ply, false) end
    if GW4X.QuickKnife then GW4X.QuickKnife.Cancel(ply, false) end
    local killstreaks = GW4X.Killstreaks
    if killstreaks and killstreaks.CancelSentryPlacement then killstreaks.CancelSentryPlacement(ply) end
    ply.GW4XOMASwitch = nil

    local expires = CurTime() + RECOVERY_TIME
    active[ply] = {pistol = pistol, previous = previous, expires = expires}
    ply:SetNW2Entity(SIDEARM, pistol)
    ply:SetNW2Bool("IW4LastStand", true)
    ply:SetNW2Float("GW4X_DeathstreakUntil", expires)
    selectImmediately(ply, pistol)
    local ready = CurTime() + IW4.Anim.BeginLastStand(ply)
    ply:SetNW2Float(READY, ready)
    pistol:SetNextPrimaryFire(math.max(ready, pistol:GetNextPrimaryFire()))
    pistol:SetNextSecondaryFire(math.max(ready, pistol:GetNextSecondaryFire()))
    IW4.PlayLocalSound(ply, "mp_last_stand")

    if armor > 0 then ply:SetArmor(0) end
    damage:SetDamage(math.max(0, remaining - 1))
end

hook.Add("Think", "GW4X.FinalStand.Recover", function()
    local now = CurTime()
    for ply, state in pairs(active) do
        if not IsValid(ply) or not ply:Alive() then finish(ply, false)
        elseif now >= state.expires then finish(ply, true, true) hook.Run("GW4XFinalStandSurvived", ply)
        elseif not IsValid(state.pistol) or state.pistol:GetOwner() ~= ply then finish(ply, true) end
    end
end)

local function blockWhileDown(ply)
    if active[ply] then return false end
end
hook.Add("PlayerCanPickupWeapon", "GW4X.FinalStand.Sidearm", blockWhileDown)
hook.Add("CanPlayerEnterVehicle", "GW4X.FinalStand.Vehicle", blockWhileDown)
hook.Add("PlayerDroppedWeapon", "GW4X.FinalStand.Temporary", function(_, weapon)
    if IsValid(weapon) and weapon.GW4XFinalStandTemporary then weapon:Remove() end
end)

for _, event in ipairs({"PostPlayerDeath", "PlayerSpawn", "PlayerDisconnected"}) do
    hook.Add(event, "GW4X.FinalStand.Cleanup", function(ply) finish(ply, false) end)
end
for _, event in ipairs({"GW4XRoundStarted", "GW4XRoundEnded", "PostCleanupMap"}) do
    hook.Add(event, "GW4X.FinalStand.Cleanup", function()
        for ply in pairs(active) do finish(ply, true) end
    end)
end
