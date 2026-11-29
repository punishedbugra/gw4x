if SERVER then
 AddCSLuaFile();AddCSLuaFile("weapons/weapon_gw4x_quickknife.lua")
 include("gw4x_quickknife/sv_resources.lua")
end
GW4X.QuickKnife=GW4X.QuickKnife or {}
local Q=GW4X.QuickKnife
Q.Class="weapon_gw4x_quickknife"
for name,setting in pairs({fleshdmg={150,"Stab damage"},worlddmg={7,"Swipe damage"},range={64,"Knife reach"},lunge={250,"Forward stab lunge"}})do
 CreateConVar("sv_mw2knife_"..name,tostring(setting[1]),{FCVAR_ARCHIVE,FCVAR_REPLICATED},setting[2],0)
end
for name,data in pairs({swing={CHAN_ITEM,"swing",2},hitworld={CHAN_STATIC,"impact_other",3},stab={CHAN_STATIC,"stab",2},slice={CHAN_STATIC,"slice",2}})do
 local clips={};for i=1,data[3]do clips[i]="h2h_knife_"..data[2]..i..".wav"end
 sound.Add({name="mw2knife_"..name,channel=data[1],volume=1,level=60,pitch=100,sound=clips})
end
if SERVER then
 function Q.Cancel(ply,restore)
  if not IsValid(ply)then return end
  local state=ply.GW4XQuickKnife
  if not state then return end
  ply.GW4XQuickKnife=nil
  if restore and ply:Alive()and(not IsValid(ply:GetActiveWeapon())or ply:GetActiveWeapon()==state.weapon)then
   local previous=state.previous
   if not IsValid(previous)or previous:GetOwner()~=ply then
    for _,wep in ipairs(ply:GetWeapons())do if wep~=state.weapon then previous=wep;break end end
   end
   if IsValid(previous)then ply:SelectWeapon(previous:GetClass())end
  end
  if IsValid(state.weapon)and state.weapon:GetOwner()==ply then ply:StripWeapon(Q.Class)end
 end
 function Q.Start(ply)
  if IsValid(ply) and GW4X.Killstreaks and GW4X.Killstreaks.UseMelee and GW4X.Killstreaks.UseMelee(ply) then return true end
  if not IsValid(ply)or not ply:IsPlayer()or not ply:Alive()or ply:InVehicle()or ply.GW4XQuickKnife or GW4X.Rules.CountdownLocked()
   or ply:GetNW2Bool("IW4LastStand",false)or CurTime()<(ply.GW4XKnifeAfter or 0)or IsValid(ply:GetNW2Entity("GW4X_StreakView"))then return false end
  local old=ply:GetActiveWeapon()
  if IsValid(old)and old:GetClass()==Q.Class then return false end
  if GW4X.LoadoutActions then GW4X.LoadoutActions.Cancel(ply,true);old=ply:GetActiveWeapon()end
  local state={previous=old};ply.GW4XQuickKnife=state
  ply:SetSuppressPickupNotices(true);local wep=ply:Give(Q.Class);ply:SetSuppressPickupNotices(false)
  if not IsValid(wep)then ply.GW4XQuickKnife=nil;return false end
  state.weapon=wep;ply.GW4XKnifeAfter=CurTime()+.7
  ply:SetActiveWeapon(NULL);ply:SelectWeapon(Q.Class)
  return true
 end
 local function command(ply)Q.Start(ply)end
 local function retire()
  hook.Remove("Think","mw2_swapback")
  concommand.Add("quick_mw2knife",command)
 end
 retire();hook.Add("InitPostEntity","GW4X.QuickKnife.Reference",retire);hook.Add("OnReloaded","GW4X.QuickKnife.Reference",retire)
 for _,event in ipairs({"PlayerDeath","PlayerSpawn","PlayerDisconnected"})do
  hook.Add(event,"GW4X.QuickKnife.Cleanup",function(ply)Q.Cancel(ply,false)end)
 end
 hook.Add("PlayerSwitchWeapon","GW4X.QuickKnife.Switch",function(ply,old,new)
  local state=ply.GW4XQuickKnife
  if state and old==state.weapon and new~=old then timer.Simple(0,function()if IsValid(ply)and ply.GW4XQuickKnife==state then Q.Cancel(ply,false)end end)end
 end)
 hook.Add("PlayerDroppedWeapon","GW4X.QuickKnife.Drop",function(ply,wep)if wep:GetClass()==Q.Class then Q.Cancel(ply,false);if IsValid(wep)then wep:Remove()end end end)
end
-- Use the weapon base's existing melee input; no additional input networking.
hook.Add("MWBase_TakeMeleeBind","GW4X.QuickKnife.Melee",function(wep)
 if not IsValid(wep)or not wep:GetClass():StartWith("mg_")then return end
 local ply=wep:GetOwner()
 if SERVER and IsValid(ply)and ply:GetInfoNum("gw4x_control_melee",-1)<0 then Q.Start(ply)end
 return true
end)
if CLIENT then
 local function retire()hook.Remove("Think","mw2_swapback")end
 retire();hook.Add("InitPostEntity","GW4X.QuickKnife.Reference",retire);hook.Add("OnReloaded","GW4X.QuickKnife.Reference",retire)
end
