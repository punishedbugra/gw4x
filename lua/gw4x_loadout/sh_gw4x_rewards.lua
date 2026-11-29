if SERVER then AddCSLuaFile() end
local L=GW4X.Loadouts
local ROOT="gw4x_loadout/equipment_hud/"
if CLIENT then
 scripted_ents.Register({Type="anim",Base="base_anim",Draw=function(self)
  if not (GW4X.Killcam and GW4X.Killcam.IsActive()) then self:DrawModel() end
 end},"gw4x_scavenger_pack")
 local pain=Material(ROOT.."combathigh_overlay.png","smooth")
 local painIcon=Material("gw4x_loadout/deathstreaks/cardicon_painkiller.png","smooth")
 function L.DrawPainkillerOverlay()
  surface.SetMaterial(pain);surface.SetDrawColor(255,255,255,255)
  surface.DrawTexturedRect(0,0,ScrW(),ScrH())
 end
 local pickup=Material(ROOT.."scavenger_pickup.png","smooth")
 local pickupStarted
 net.Receive("GW4X_ScavengerPickup",function()
  pickupStarted=CurTime()
  if IsValid(LocalPlayer()) then LocalPlayer():EmitSound("gw4x/equipment/mp_scavenger_pack_pickup.wav",0,100,.8) end
 end)
 hook.Add("HUDPaint","GW4X.Scavenger.Pickup",function()
  if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
  if not pickupStarted or not IsValid(LocalPlayer()) or not LocalPlayer():Alive() then return end
  local elapsed=CurTime()-pickupStarted
  if elapsed>=1.1 then pickupStarted=nil;return end
  if GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen() then return end
  local scale=ScrH()/1080
  local fade=math.Clamp((elapsed-.3)/.8,0,1)
  surface.SetMaterial(pickup);surface.SetDrawColor(255,255,255,255*(1-fade))
  surface.DrawTexturedRect(ScrW()/2-72*scale,ScrH()*.58,144*scale,72*scale)
 end)
 hook.Add("DrawOverlay","GW4X.Painkiller.Overlay",function()
  if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
  if GW4X.Killcam and GW4X.Killcam.IsActive() then return end
  local ply=LocalPlayer()
  if not IsValid(ply) or not ply:Alive() or ply:GetNW2String("GW4X_Deathstreak","")~="painkiller"
   or ply:GetNW2Float("GW4X_DeathstreakUntil",0)<=CurTime() or GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen() then return end
  L.DrawPainkillerOverlay()
  local w,h=ScrW(),ScrH()
  local size=h*.056
  local left=math.ceil(ply:GetNW2Float("GW4X_DeathstreakUntil",0)-CurTime())
  surface.SetMaterial(painIcon)
  surface.SetDrawColor(255,255,255,215)
  surface.DrawTexturedRect(w*.5-size*.5,h*.66,size,size)
  draw.SimpleTextOutlined(string.format("0:%02d",math.max(0,left)),GW4X.Callsign.Font(h*.026,true),
   w*.5,h*.725,Color(244,220,57),TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,2,Color(36,31,12,240))
 end)
 return
end
util.AddNetworkString("GW4X_ScavengerPickup")
for _,name in ipairs({"weap_semtex_beep_2sec","semtex_first_beep","mp_scavenger_pack_pickup"}) do resource.AddFile("sound/gw4x/equipment/"..name..".wav") end
for _,name in ipairs({"combathigh_overlay","scavenger_pickup","dpad_tacticalinsert"}) do resource.AddFile("materials/"..ROOT..name..".png") end
function L.EligibleDeathstreak(ply,classID,record,deaths)
 if GW4X.Rules and GW4X.Rules.Value("deathstreaks")==0 then return "" end
 local selected=record.deathstreak or (L.Classes[classID] or {}).deathstreak
 local perks = L.ClassPerks(classID, record)
 local hardline = perks.perk2 == "hardline" and L.HasUnlockedPro(ply,"hardline")
  and (not GW4X.Rules or GW4X.Rules.Value("perks") == 1)
 for _,entry in ipairs(L.DeathstreakRoster) do
  if (entry.id==selected or entry.name==selected) and deaths>=tonumber(entry.unlock:match("%d+"))-(hardline and entry.id~="final_stand" and 1 or 0) then return entry.id end
 end
 return ""
end
function L.ActivateDeathstreak(ply,classID,record)
 local active=L.EligibleDeathstreak(ply,classID,record,ply.GW4XDeathsWithoutKill or 0)
 ply:SetNW2String("GW4X_Deathstreak",active)
 ply:SetNW2Float("GW4X_DeathstreakUntil",active=="painkiller" and CurTime()+10 or 0)
 return active
end
local packModel="models/gw4x/equipment/scavenger_pack.mdl"
resource.AddFile(packModel)
for _,name in ipairs({"mtl_scavenger_pack.vmt","mtl_scavenger_pack_metal.vmt","prop_sacvenger_pack_col.vtf"}) do
 resource.AddSingleFile("materials/models/gw4x/equipment/mc/"..name)
end
local PACK={Type="anim",Base="base_anim",PrintName="Scavenger Pack",Spawnable=false}
function PACK:Initialize()
 self:SetModel(packModel);self:SetMoveType(MOVETYPE_FLYGRAVITY)
 self:SetSolid(SOLID_BBOX);self:SetCollisionBounds(self:GetModelBounds())
 self:SetCollisionGroup(COLLISION_GROUP_DEBRIS);self.GW4XExpires=CurTime()+60
end
function PACK:Think()
 local ply=self:GetOwner()
 if not IsValid(ply) or CurTime()>self.GW4XExpires then self:Remove();return end
 if ply:Alive() and ply:GetNW2Bool("IW4Perk_specialty_scavenger",false) and not (GW4X.Rules and GW4X.Rules.Value("perks")==0)
  and ply:GetPos():DistToSqr(self:GetPos())<50^2 then
  local class=ply:GetNW2String("GW4X_AppliedLoadoutClass","")
  local record=ply.GW4XAppliedLoadout
  local took=false
  for _,slot in ipairs({"primary","secondary"}) do
   local weapon=record and ply:GetWeapon(record[slot] or "")
   if IsValid(weapon) and weapon:GetPrimaryAmmoType()>=0 then
    took=(ply:GiveAmmo(math.max(1,weapon:GetMaxClip1()),weapon:GetPrimaryAmmoType(),true) or 0)>0 or took
   end
  end
  local entry=L.GetClassEquipment(class,record,"equipment")
  if entry and entry.id~="blast_shield" and L.GetEquipmentCount(ply,"equipment")<entry.count then
   L.SetEquipmentCount(ply,"equipment",entry.count)
   took=true
  end
  if took then L.AddProProgress(ply,"scavenger");net.Start("GW4X_ScavengerPickup");net.Send(ply);self:Remove();return end
 end
 self:NextThink(CurTime()+.1);return true
end
scripted_ents.Register(PACK,"gw4x_scavenger_pack")
local function killed(victim,attacker)
 if not IsValid(attacker) or not attacker:IsPlayer() or attacker==victim or CoDHUD.Factions.Relation(attacker,victim)~="enemy" then return end
 attacker.GW4XDeathsWithoutKill=0
 if not attacker:GetNW2Bool("IW4LastStand",false) and attacker:GetNW2String("GW4X_Deathstreak","")=="final_stand" then
  attacker:SetNW2String("GW4X_Deathstreak","")
 end
 if GW4X.Rules and GW4X.Rules.Value("perks")==0 then return end
 local perks=L.ClassPerks(attacker:GetNW2String("GW4X_AppliedLoadoutClass",""),attacker.GW4XAppliedLoadout)
 if perks.perk1~="scavenger" then return end
 local pack=ents.Create("gw4x_scavenger_pack")
 if not IsValid(pack) then return end
 pack:SetPos(victim:GetPos()+Vector(0,0,8));pack:SetOwner(attacker);pack:Spawn()
end
hook.Add("PlayerDeath","GW4X.Rewards.Death",function(victim,_,attacker)
 if CoDHUD_RoundStarting or CoDHUD_RoundEnding then return end
 if victim:GetNW2String("GW4X_Deathstreak","")=="martyrdom" then
  local frag=ents.Create("gw4x_equipment_projectile")
  if IsValid(frag) then
   frag:SetEquipmentKind("frag")
   frag:SetFuseAt(CurTime()+4)
   frag.GW4XThrower,frag.GW4XMartyrdom=victim,true
   frag:SetOwner(victim)
   frag:SetPos(victim:GetPos()+Vector(0,0,20))
   frag:Spawn()
  end
 end
 victim.GW4XDeathsWithoutKill=(victim.GW4XDeathsWithoutKill or 0)+1
 victim.GW4XDeathCountedTick=engine.TickCount()
 victim:SetNW2String("GW4X_Deathstreak","");victim:SetNW2Float("GW4X_DeathstreakUntil",0)
 killed(victim,attacker)
end)
hook.Add("OnNPCKilled","GW4X.Rewards.NPC",killed)
local function clearCopies()
 for _,ply in ipairs(player.GetAll()) do
  ply.GW4XCopycatPending,ply.GW4XCopycatLife=nil,nil
 end
end
hook.Add("GW4XRoundEnded","GW4X.Rewards.CopycatReset",clearCopies)
hook.Add("PostCleanupMap","GW4X.Rewards.CopycatReset",clearCopies)
hook.Add("GW4XRoundStarted","GW4X.Rewards.Reset",function()
 clearCopies()
 for _,ply in ipairs(player.GetAll()) do
  ply.GW4XDeathsWithoutKill,ply.GW4XDeathCountedTick=0,nil
 end
end)
