-- Project-owned callsign persistence. Client input selects catalog IDs, never arbitrary files.
if not SERVER then return end
AddCSLuaFile("gw4x_pausemenu/sh_callsign_catalog.lua")
AddCSLuaFile("gw4x_pausemenu/cl_callsign.lua")
AddCSLuaFile("gw4x_pausemenu/cl_callcards.lua")
include("gw4x_pausemenu/sh_callsign_catalog.lua")
local C = GW4X.Callsign
local function retireStandalone()
    if not hook.Remove then return end
    for _,entry in ipairs({{"PlayerDeath","mw2cc_playerdeath"},{"PostEntityTakeDamage","mw2cc_postentitytakedamage"},
        {"LambdaOnKilled","mw2cc_lambdaonkilled"},{"OnEntityCreated","mw2cc_cosmeticassignment"}})do hook.Remove(entry[1],entry[2])end
end
retireStandalone()
hook.Add("InitPostEntity","GW4X.Callsign.RetireStandalone",retireStandalone)
hook.Add("OnReloaded","GW4X.Callsign.RetireStandalone",retireStandalone)
util.AddNetworkString("GW4X_CallsignSave")
util.AddNetworkString("GW4X_CallsignDeath")
util.AddNetworkString("GW4X_CallsignAnnouncement")

local costs = { uav = 3, care_package = 4, counter_uav = 4, sentry_gun = 5, predator_missile = 5, precision_airstrike = 6,
    harrier_strike = 7, attack_helicopter = 7, emergency_airdrop = 8, pave_low = 9, stealth_bomber = 9,
    chopper_gunner = 11, ac130 = 11, emp = 15, tactical_nuke = 25 }
function C.ValidateRewards(raw)
    local result, seen = {}, {}
    for id in string.gmatch(string.sub(tostring(raw or ""), 1, 256), "[^,]+") do
        local cost = costs[id]
        if cost and not seen[cost] and #result < 3 then seen[cost] = true result[#result + 1] = id end
    end
    table.sort(result, function(a, b) return costs[a] < costs[b] end)
    return table.concat(result, ",")
end

local function apply(ply, banner, emblem, title, rewards, persist, unlocks)
    banner = C.Find("banners", banner) or C.Assets.banners[1]
    emblem = C.Find("emblems", emblem) or C.Assets.emblems[1]
    title = string.sub(tostring(title or ""), 1, 4096)
    if utf8 and utf8.force and utf8.sub then title = utf8.sub(utf8.force(title), 1, 64)
    else title = string.sub(title, 1, 64) end
    title = string.gsub(title, "[%c]", "")
    rewards = C.ValidateRewards(rewards)
    unlocks = string.gsub(string.sub(tostring(unlocks or ""), 1, 256), "[^%w_,]", "")
    ply:SetNW2String("GW4X_CallsignBanner", banner.id)
    ply:SetNW2String("GW4X_CallsignEmblem", emblem.id)
    ply:SetNW2String("GW4X_CallsignTitle", title)
    ply:SetNW2String("GW4X_CallsignRewards", rewards)
    ply:SetNW2String("GW4X_KillstreakUnlocks", unlocks)
    if persist and not ply:IsBot() then
        ply:SetPData("GW4X_Callsign", util.TableToJSON({ banner = banner.id, emblem = emblem.id, title = title, rewards = rewards, unlocks = unlocks }))
    end
end

hook.Add("PlayerInitialSpawn", "GW4X.Callsign.Load", function(ply)
    local stored = not ply:IsBot() and util.JSONToTable(ply:GetPData("GW4X_Callsign", "{}")) or {}
    if not istable(stored) then stored = {} end
    apply(ply, stored.banner, stored.emblem, stored.title, stored.rewards or GW4X.Killstreaks.DefaultRewards, false, stored.unlocks)
end)

net.Receive("GW4X_CallsignSave", function(length, ply)
    if not IsValid(ply) or length > 8192 or (ply.GW4XCallsignSaveAt or 0) > CurTime() then return end
    ply.GW4XCallsignSaveAt = CurTime() + 0.2
    apply(ply, net.ReadString(), net.ReadString(), net.ReadString(), net.ReadString(), true, net.ReadString())
end)

local function dispatch(recipient, subject, victim)
    if not IsValid(recipient) or not recipient:IsPlayer() or recipient:IsBot() or not IsValid(subject) then return end
    if not (subject:IsPlayer() or subject.IsNPC and subject:IsNPC() or subject.IsNextBot and subject:IsNextBot()) then return end
    net.Start("GW4X_CallsignDeath")
    net.WriteEntity(subject)
    net.WriteString(subject:GetNW2String("GW4X_CallsignBanner", "cardtitle_default"))
    net.WriteString(subject:GetNW2String("GW4X_CallsignEmblem", "cardicon_default"))
    net.WriteString(subject:GetNW2String("GW4X_CallsignTitle", ""))
    net.WriteString(subject:IsPlayer() and subject:Nick() or "#" .. subject:GetClass())
    net.WriteFloat(subject:GetNW2Float("CoDHUD_XP", 0))
    net.WriteBool(victim)
    net.Send(recipient)
end
hook.Add("PlayerDeath", "GW4X.Callsign.Death", function(victim, _, attacker)
    if not IsValid(attacker) or attacker == victim then return end
    dispatch(victim, attacker, true)
    dispatch(attacker, victim, false)
end)

local streaks=setmetatable({},{__mode="k"})
local function combatant(entity)
    return IsValid(entity)and(entity:IsPlayer()or entity.IsNPC and entity:IsNPC()or entity.IsNextBot and entity:IsNextBot())
end
local function announce(ply,comment)
    if not combatant(ply)then return end
    net.Start("GW4X_CallsignAnnouncement")
    net.WriteEntity(ply)
    net.WriteString(ply:GetNW2String("GW4X_CallsignBanner","cardtitle_default"))
    net.WriteString(ply:GetNW2String("GW4X_CallsignEmblem","cardicon_default"))
    net.WriteString(ply:GetNW2String("GW4X_CallsignTitle",""))
    net.WriteString(ply:IsPlayer()and ply:Nick()or"#"..ply:GetClass())
    net.WriteFloat(ply:GetNW2Float("CoDHUD_XP", 0))
    net.WriteString(comment)
    net.Broadcast()
end
C.Announce=announce
hook.Add("GW4XMultiKill", "GW4X.Callsign.Multi", function(attacker, count)
    announce(attacker, count == 2 and "DOUBLE KILL!" or count == 3 and "TRIPLE KILL!" or "MULTI KILL!")
end)
local function tally(victim,attacker,inflictor)
    if not combatant(attacker)or attacker==victim then return end
    local relation=CoDHUD and CoDHUD.Factions and CoDHUD.Factions.Relation
    if relation and relation(attacker,victim)=="friendly"then return end
    local state=streaks[attacker]or {kills=0}
    state.kills=state.kills+1
    streaks[attacker]=state
    local weapon=IsValid(inflictor) and inflictor:GetClass() or ""
    local knife=weapon=="weapon_gw4x_quickknife"
     or IsValid(inflictor) and inflictor.GetEquipmentKind and inflictor:GetEquipmentKind()=="throwing_knife"
    if not knife and CoDHUD.RecordMultiKill then CoDHUD.RecordMultiKill(attacker) end
    if victim.GetClass and victim:GetClass()=="npc_strider"then announce(attacker,"DESTROYED STRIDER!")end
    if state.kills%5==0 then
        announce(attacker,"killstreak:"..state.kills)
        hook.Run("GW4XCallsignKillstreak",attacker,state.kills)
    end
end
hook.Add("PlayerDeath","GW4X.Callsign.Announcements",function(victim,inflictor,attacker)
    streaks[victim]=nil;tally(victim,attacker,inflictor)
end)
local function npcDeath(victim,attacker,inflictor)
    if victim.GW4XCallsignDeathHandled then return end
    victim.GW4XCallsignDeathHandled=true
    streaks[victim]=nil;dispatch(attacker,victim,false);tally(victim,attacker,inflictor)
end
hook.Add("OnNPCKilled","GW4X.Callsign.NPCAnnouncements",npcDeath)
hook.Add("PostEntityTakeDamage","GW4X.Callsign.NextbotDeath",function(victim,damage)
    if IsValid(victim)and not victim:IsPlayer()and victim:IsNextBot()and victim:Health()<=0 then npcDeath(victim,damage:GetAttacker(),damage:GetInflictor())end
end)
hook.Add("LambdaOnKilled","GW4X.Callsign.LambdaDeath",function(victim,damage)npcDeath(victim,damage:GetAttacker(),damage:GetInflictor())end)
hook.Add("OnEntityCreated","GW4X.Callsign.NPCCosmetics",function(entity)
    timer.Simple(0,function()
        if not combatant(entity)or entity:IsPlayer()then return end
        apply(entity,C.Assets.banners[math.random(#C.Assets.banners)].id,C.Assets.emblems[math.random(#C.Assets.emblems)].id,"","",false)
    end)
end)
hook.Add("PlayerDisconnected","GW4X.Callsign.Disconnect",function(ply)streaks[ply]=nil end)
hook.Add("GW4XRoundStarted","GW4X.Callsign.Reset",function()streaks=setmetatable({},{__mode="k"})end)
