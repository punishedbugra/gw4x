-- Quicknade's supplied animations, integrated with GW4X slot reserves.
if SERVER then AddCSLuaFile() end
local G = {}
GW4X.Grenades = G
local L = GW4X.Loadouts
local PROJECTILE = "gw4x_equipment_projectile"
G.Animated = {frag=true, semtex=true, flash=true, stun=true, smoke=true}
G.RadioDrawTime = 0
-- The C4 putaway is compiled at 100 fps; MW2 plays its 37 frames at 30 fps.
G.C4PutawayTime = 36/30
local controlUnitSequences = { "pullout", "idle", "putaway" }
G.ControlUnitPhase = { pullout = 1, idle = 2, putaway = 3 }
G.ViewModel = "models/weapons/throwback/c_cod4_frag.mdl"
G.WorldModel = "models/weapons/throwback/item/cod4_m67_frag.mdl"
sound.Add({name="GW4X.Grenade.Pin", channel=CHAN_ITEM, volume=1, level=65, pitch=100, sound="gw4x/audio/us_grenade_pin.wav"})
sound.Add({name="GW4X.Grenade.Throw", channel=CHAN_ITEM, volume=1, level=65, pitch=100, sound="gw4x/audio/grenade_toss.wav"})
hook.Add("EntityEmitSound","GW4X.Grenades.NoSourceTick",function(data)
 if data.SoundName==")weapons/grenade/tick1.wav" or data.SoundName=="weapons/grenade/tick1.wav" then return false end
end)

function G.IsFrag(ent)
 if not IsValid(ent) then return false end
 if ent:GetClass() == PROJECTILE then return ent:GetEquipmentKind() == "frag" end
 -- Never infer throwability from FL_GRENADE: it also includes launcher rounds.
 return ent:GetClass() == "npc_grenade_frag"
end
function G.CanGrab(ply, ent)
 if not G.IsFrag(ent) or IsValid(ent.GW4XHeldBy) or IsValid(ent:GetParent()) then return false end
 local from, to = ply:GetShootPos(), ent:WorldSpaceCenter()
 if from:DistToSqr(to) > 80*80 then return false end
 local trace = util.TraceLine({start=from,endpos=to,filter=ply,mask=MASK_SOLID})
 return not trace.Hit or trace.Entity == ent
end
function G.FindThrowback(ply)
 local chosen, distance
 for _,ent in ipairs(ents.FindInSphere(ply:GetShootPos(),80)) do
  if G.CanGrab(ply,ent) then
   local d=ply:GetShootPos():DistToSqr(ent:WorldSpaceCenter())
   if not distance or d<distance then chosen,distance=ent,d end
  end
 end
 return chosen
end
function G.Play(weapon, sequence, duration)
 local ply=weapon:GetOwner()
 if not IsValid(ply) then return end
 local vm=ply:GetViewModel()
 if not IsValid(vm) then return end
 local equipment=weapon.GW4XEquipmentAnimation
 if (equipment or weapon.EquipmentID == "c4" or weapon.EquipmentID == "control_unit")
  and vm:GetModel() ~= weapon.ViewModel then
  if not SERVER then return end
  vm:SetWeaponModel(weapon.ViewModel, weapon)
 end
 local id=vm:LookupSequence(sequence)
 if not id or id<0 then return end
 if equipment then vm:SetBodygroup(0,1) end
 vm:SendViewModelMatchingSequence(id)
 vm:SetPlaybackRate(duration and vm:SequenceDuration(id)/duration or 1)
 return vm,id
end
function G.PlayControlUnit(weapon, phase)
 local vm, id=G.Play(weapon,controlUnitSequences[phase])
 if not IsValid(vm) then return end
 vm:SetBodygroup(0,1) -- The compiled bodygroup defaults to a blank mesh.
 local duration=vm:SequenceDuration(id)
 if SERVER then
  weapon:SetNW2Float("GW4X_ControlUnitStart",CurTime())
  weapon:SetNW2Int("GW4X_ControlUnitPhase",phase)
  if phase~=G.ControlUnitPhase.idle then
   weapon:EmitSound("gw4x/killstreaks/support/wpfoly_uav_control_unit_"..controlUnitSequences[phase]..".wav",60)
  end
 end
 return duration
end

function G.SyncControlUnit(weapon,vm)
 if not IsValid(vm) or vm:GetModel()~=weapon.ViewModel then return end
 local phase=weapon:GetNW2Int("GW4X_ControlUnitPhase",0)
 local sequence=controlUnitSequences[phase] or controlUnitSequences[1]
 if weapon.GW4XControlUnitPhase~=phase then
  local id=vm:LookupSequence(sequence)
  if not id or id<0 then return end
  weapon.GW4XControlUnitPhase=phase
  weapon.GW4XControlUnitSequence=id
  weapon.GW4XControlUnitDuration=math.max(.01,vm:SequenceDuration(id))
  weapon.GW4XControlUnitElapsed=math.max(0,CurTime()-weapon:GetNW2Float("GW4X_ControlUnitStart",CurTime()))
  weapon.GW4XControlUnitFrame=FrameNumber()
 end
 local id=weapon.GW4XControlUnitSequence
 if vm:GetSequence()~=id then vm:SetSequence(id) end
 if vm:GetBodygroup(0)~=1 then vm:SetBodygroup(0,1) end
 local frame=FrameNumber()
 if weapon.GW4XControlUnitFrame~=frame then
  weapon.GW4XControlUnitFrame=frame
  if phase~=0 then weapon.GW4XControlUnitElapsed=weapon.GW4XControlUnitElapsed+FrameTime() end
 end
 vm:SetCycle(phase==G.ControlUnitPhase.idle and 0 or
  math.min(1,weapon.GW4XControlUnitElapsed/weapon.GW4XControlUnitDuration))
end

function G.ReleaseAnimation(weapon, sequence)
 weapon:SetNW2Bool("GW4X_Released",true)
 weapon:SetNW2Float("GW4X_ReleasedAt",CurTime())
 if SERVER and (sequence=="detonator_fire" or sequence=="putaway") and weapon.EquipmentID=="c4" then
  local owner=weapon:GetOwner()
  timer.Simple(.1,function()
   if not IsValid(weapon) or not IsValid(owner) or owner:GetActiveWeapon() ~= weapon then return end
   if weapon:GetNW2Bool("GW4X_RadioCall", false) or L.Mines.HasPlacedC4(owner) then
    weapon:EmitSound(L.Mines.C4Sounds.click, 65)
   end
  end)
 end
 return G.Play(weapon,sequence,sequence=="putaway" and weapon.EquipmentID=="c4" and G.C4PutawayTime or nil)
end
-- Reconcile the first replicated stage once; never restart the animation each tick.
function G.SyncAnimation(weapon)
 if not CLIENT then return end
 local ply=weapon:GetOwner()
 if not IsValid(ply) or ply~=LocalPlayer() or ply:GetActiveWeapon()~=weapon then return end
 local started=weapon:GetNW2Float("GW4X_PrimedAt",0)
 if started<=0 then return end
 local released=weapon:GetNW2Float("GW4X_ReleasedAt",0)
 local detonator=weapon.EquipmentID=="c4" and weapon:GetNW2Bool("GW4X_Detonator",false)
 if weapon.EquipmentID=="c4" and released<=0 and not detonator then return end
 local back=weapon:GetNW2Bool("GW4X_Throwback",false)
 local radio=weapon:GetNW2Bool("GW4X_RadioCall",false)
 local equipment=weapon.GW4XEquipmentAnimation
 local duration=equipment and weapon:GetNW2Float("GW4X_EquipmentDrawTime",equipment.drawTime)
  or radio and G.RadioDrawTime or back and .4 or .8
 local elapsed=CurTime()-(released>0 and released or started)
 local sequence
 if released>0 then
  sequence=radio and "putaway" or detonator and "detonator_fire" or "throw"
 elseif equipment then
  if equipment.prime and weapon:GetNW2Bool("GW4X_MarkerPrimed",false) then
   sequence=equipment.prime
  else
   sequence=elapsed>=duration and equipment.idle or equipment.draw
  end
 elseif elapsed>=duration then sequence="idle"
 else sequence=weapon.GW4XMineAnimation and "pullout" or back and "pickup" or "pullpin" end
 local stage=started..":"..released..":"..sequence
 if weapon.GW4XAnimationStage==stage then return end
 local putaway=sequence=="putaway" and G.C4PutawayTime
 local vm,id=G.Play(weapon,sequence,putaway or not equipment and released==0 and sequence~="idle" and duration or nil)
 if not IsValid(vm) then return end
 weapon.GW4XAnimationStage=stage
 if sequence~="idle" then
  vm:SetCycle(math.Clamp(elapsed/math.max(.01,putaway or released>0 and vm:SequenceDuration(id) or duration),0,.999))
 end
end
-- Remove the supplied standalone addon's duplicate entry points when it is mounted.
-- Its original client message can remove an arbitrary grenade, so it must not survive
-- alongside GW4X's server-authoritative pickup and fuse handling.
local function retireReference()
 for _,entry in ipairs({{"SetupMove","Quicknade.Move"},{"OnEntityCreated","QuickGrenade.Created"},
  {"PlayerCanPickupWeapon","QuickGrenade.Pick"},{"PlayerSwitchWeapon","HolsterQuickGrenade"},
  {"EntityEmitSound","ReplaceGrenadeSound"},{"PopulateToolMenu","QG_Spawnmenu"},
  {"HUDPaint","GrenadeTimer"},{"HUDPaint","MW2_Grenade_Final_Fixed"},{"HUDShouldDraw","QG_HideDefaultCrosshair"}}) do
  hook.Remove(entry[1],entry[2])
 end
 timer.Remove("QG_SafeTime");timer.Remove("QG_PreSafeTime")
 if SERVER then
  if net.Receivers and net.Receivers["quicknade_nwvar"] then net.Receive("Quicknade_NWVar",function()end) end
  for _,ply in ipairs(player.GetAll()) do
   timer.Remove("QuickGrenade_Blowhands_"..ply:EntIndex())
   timer.Remove("QuickGrenade_SwapBack_"..ply:EntIndex())
  end
 else
  if net.Receivers and net.Receivers["quicknade_pick"] then net.Receive("Quicknade_Pick",function()end) end
  concommand.Add("+quick_grenade",function()RunConsoleCommand("+gw4x_equipment")end)
  concommand.Add("-quick_grenade",function()RunConsoleCommand("-gw4x_equipment")end)
 end
end
hook.Add("InitPostEntity","GW4X.Grenades.RetireReference",retireReference)
hook.Add("OnReloaded","GW4X.Grenades.RetireReference",retireReference)
timer.Simple(0,retireReference)
if SERVER then
 hook.Add("OnEntityCreated", "GW4X.Frag.RemoveTrail", function(trail)
  if trail:GetClass() ~= "env_spritetrail" then return end
  timer.Simple(0, function()
   if not IsValid(trail) then return end
   local grenade = trail:GetParent()
   if IsValid(grenade) and grenade:GetClass() == "npc_grenade_frag" then trail:Remove() end
  end)
 end)

 local function deadline(ent)
  if isnumber(ent.timer) and isnumber(ent.customFuse) then return ent.timer+ent.customFuse end
  if ent:GetClass()==PROJECTILE then return ent:GetFuseAt() end
  local saved=ent:GetSaveTable()
  local value=saved and saved.m_flDetonateTime
  if isnumber(value) and value>CurTime() then return value end
 end
 function G.Start(ply, session)
  local weapon=session.weapon
  weapon:SetNW2Float("GW4X_PrimedAt",CurTime())
  weapon:SetNW2Float("GW4X_CookAt",CurTime())
  weapon:SetNW2Float("GW4X_ReleasedAt",0)
  weapon:SetNW2Bool("GW4X_Released",false)
  weapon:SetNW2Bool("GW4X_Throwback",session.throwback~=nil)
  if session.careMarker then weapon:SetNW2Bool("GW4X_MarkerPrimed",false) end
  if weapon.EquipmentID=="c4" then
   weapon:SetNW2Bool("GW4X_Detonator",session.detonate==true)
   weapon:SetNW2Bool("GW4X_RadioCall",session.radio==true)
  end
  if weapon.EquipmentID~="frag" then return true end
  local picked=session.throwback
  local now=CurTime()
  local fuseAt=now+5
  if picked then
   if not G.CanGrab(ply,picked) then return false end
   -- Keep the incoming fuse, with enough time to complete the pickup.
   fuseAt=math.max(now+1.5,deadline(picked) or now+3)
  end
  local ent=ents.Create(PROJECTILE)
  if not IsValid(ent) then return false end
  ent:SetEquipmentKind("frag")
  ent:SetPos(ply:GetShootPos())
  ent:SetFuseAt(fuseAt)
  ent.GW4XPrimedAt,ent.GW4XThrownBack=now,picked~=nil -- Master Chef / Hot Potato challenges
  ent.GW4XThrower=ply
  ent:SetOwner(ply)
  ent:Spawn()
  weapon:SetNW2Float("GW4X_FuseAt",fuseAt)
  if picked then
   picked:Remove()
  else
   weapon:SetClip1(math.max(0,weapon:Clip1()-1))
   L.SetEquipmentCount(ply,session.slot,weapon:Clip1())
  end
  session.primed=ent
  ent.GW4XHeldBy=ply
  ent.GW4XThrower=ply
  ent:SetOwner(ply)
  ent:SetParent(ply)
  ent:SetLocalPos(Vector(0,0,48))
  ent:SetNoDraw(true)
  ent:SetNotSolid(true)
  local phys=ent:GetPhysicsObject()
  if IsValid(phys) then phys:EnableMotion(false) end
  return true
 end
 function G.Drop(ply,session,throw)
  local ent=session.primed
  session.primed=nil
  if not IsValid(ent) then return end
  ent.GW4XHeldBy=nil
  if throw then ent.GW4XReleasedAt=CurTime() end
  ent:SetParent(nil)
  ent:SetNoDraw(false)
  ent:SetNotSolid(false)
  local frag=G.IsFrag(ent)
  if frag then
   -- Keep Quicknade's release position, force and spin, including forced drops.
   ent:SetPos(throw and ply:GetShootPos()+ply:GetAimVector()*-25+ply:GetRight()-Vector(0,0,3.5)
    or ply:GetPos()+Vector(0,0,40))
  else
   local origin=ply:GetShootPos()
   local trace=util.TraceHull({start=origin,endpos=origin+ply:GetAimVector()*18,
    mins=Vector(-3,-3,-3),maxs=Vector(3,3,3),filter={ply,ent},mask=MASK_SOLID})
   ent:SetPos(trace.HitPos)
  end
  local phys=ent:GetPhysicsObject()
  if IsValid(phys) then
   phys:EnableMotion(true);phys:Wake()
   if frag and throw then
    phys:SetMass(1)
    phys:ApplyForceCenter((ply:GetAimVector()*1.25+Vector(0,0,.1))*850)
   else
    local speed=session.careMarker and 625 or 1062.5
    phys:SetVelocity(ply:GetVelocity()+(throw and (ply:GetAimVector()*speed+Vector(0,0,85)) or Vector(0,0,0)))
   end
   if throw then phys:AddAngleVelocity(Vector(500,100,0)) end
  end
  if throw and ent:GetClass() == PROJECTILE and ent:GetEquipmentKind() == "semtex" then
   local trail = util.SpriteTrail(ent, 0, Color(255, 0, 0), true, 8, 1, .5, .5 / 9, "sprites/bluelaser1")
   if IsValid(trail) then
    ent.GW4XTrail = trail
    ent:DeleteOnRemove(trail)
   end
  end
 end
 function G.PrimeMarker(ply,session,now)
  local weapon=session.weapon
  local animation=weapon.GW4XEquipmentAnimation
  if session.markerPrimed or not animation or not animation.prime then return false end
  local vm,sequence=G.Play(weapon,animation.prime)
  if not IsValid(vm) then return false end
  session.markerPrimed=true
  local duration=math.max(.15,vm:SequenceDuration(sequence))
  session.readyAt=now+duration
  weapon:SetNW2Float("GW4X_PrimedAt",now)
  weapon:SetNW2Float("GW4X_EquipmentDrawTime",duration)
  weapon:SetNW2Bool("GW4X_MarkerPrimed",true)
  timer.Simple(animation.pinAt,function()
   if IsValid(ply) and ply.GW4XEquipmentSession==session and IsValid(weapon)
    and ply:GetActiveWeapon()==weapon then weapon:EmitSound("GW4X.Grenade.Pin") end
  end)
  return true
 end

 function G.Throw(ply,session)
  if session.thrown then return end
  local weapon=session.weapon
  if not IsValid(weapon) then return end
  local kind=weapon.EquipmentID
  if kind~="frag" and weapon:Clip1()<=0 then return end
  session.thrown=true
  local vm,sequence=G.ReleaseAnimation(weapon,"throw")
  if (session.careMarker or weapon.GW4XEquipmentAnimation) and IsValid(vm) then
   session.returnDelay=math.max(.3,vm:SequenceDuration(sequence))
  end
  weapon:EmitSound("GW4X.Grenade.Throw")
  ply:SetAnimation(PLAYER_ATTACK1)
  if kind~="frag" then weapon:SetClip1(weapon:Clip1()-1) end
  if not session.careMarker then hook.Run("GW4XEquipmentUsed",ply,kind) end
  timer.Simple(0.1,function()
   if not IsValid(ply) or ply.GW4XEquipmentSession~=session then return end
   if kind~="frag" then
    local ent=ents.Create(PROJECTILE)
    if not IsValid(ent) then return end
    ent:SetEquipmentKind(session.careMarker and "care_marker" or kind);ent.GW4XThrower=ply;ent:SetOwner(ply)
    ent:SetPos(ply:GetShootPos());ent:Spawn()
    if session.careMarker and not session.careMarker(ent) then ent:Remove();return end
    session.primed=ent
   end
   G.Drop(ply,session,true)
  end)
 end
 hook.Remove("PlayerCanPickupWeapon","GW4X.Grenades.Pickup")
 hook.Add("PlayerAmmoChanged","GW4X.Grenades.CapStockAmmo",function(ply,ammo,old,count)
  if count<=old or ammo~=game.GetAmmoID("Grenade") then return end
  local loadoutFrag=ply:GetNW2String("GW4X_Loadout_equipment","")=="frag" and L.GetEquipmentCount(ply,"equipment")>=1
  local limit=loadoutFrag and 0 or 1
  if count>limit then ply:SetAmmo(limit,ammo) end
 end)
 hook.Remove("PlayerUse","GW4X.Grenades.Throwback")
 return
end

local reticles={}
for kind,name in pairs({semtex="semtex",c4="c4",claymore="claymore",throwing_knife="knife",tactical_insertion="tacticalinsertion"}) do
 reticles[kind]=Material("gw4x_loadout/reticles/"..name..".png","smooth")
end
local cross=Material("gw4x_loadout/grenades/center_cross.png","smooth")
local grenade=Material("gw4x_loadout/grenades/grenadeicon_white.png","smooth")
local back=Material("gw4x_loadout/grenades/grenadethrowback_white.png","smooth")
local pointer=Material("gw4x_loadout/grenades/grenadepointer_white.png","smooth")
local prompt=Material("gw4x_loadout/grenades/hud_us_grenade.png","smooth")
local nearby,nextScan={},0
local binding,nextBinding="",0
local function bindLabel()
 if CurTime()<nextBinding then return binding end
 nextBinding=CurTime()+1
 local labels,seen={},{}
 for _,entry in ipairs(GW4X.LoadoutActions.Bindings)do
  local code=entry.cvar:GetInt()
  if entry.id~="tactical"and code>0 and not seen[code]then
   labels[#labels+1]=GW4X.LoadoutActions.GetBindingLabel(entry.id);seen[code]=true
  end
 end
 binding=table.concat(labels," "..GW4X.Text("or").." ");return binding
end
local function texture(mat,x,y,w,h)
 if mat:IsError() then return end
 surface.SetMaterial(mat);surface.DrawTexturedRect(x,y,w,h)
end
hook.Add("HUDShouldDraw","GW4X.Grenades.Crosshair",function(name)
 if name~="CHudCrosshair" then return end
 local ply=LocalPlayer()
 if IsValid(ply) and GW4X.LoadoutActions.IsEquipment(ply:GetActiveWeapon()) then return false end
end)
hook.Add("HUDPaint","GW4X.Grenades.HUD",function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
 local ply=LocalPlayer()
 if not IsValid(ply) or not ply:Alive() then return end
 if GW4X.Killcam and GW4X.Killcam.IsActive() then return end
 if not GW4X.LoadoutActions.CanUse() then return end
 local weapon=ply:GetActiveWeapon()
 local scale=ScrH()/1080
 local cx,cy=ScrW()/2,ScrH()/2
 surface.SetDrawColor(255,255,255,255)
 if GW4X.LoadoutActions.IsEquipment(weapon) and not weapon:GetNW2Bool("GW4X_Released",false) then
  local kind=weapon.EquipmentID
  local t=math.Clamp(CurTime()-weapon:GetNW2Float("GW4X_CookAt",CurTime()),0,5)
  local pulse=1+math.floor(t)*0.25+math.sin((t%1)*math.pi)*0.25
  local size=(kind=="frag" and 48*pulse or 48)*scale
  local mat=not weapon:GetNW2Bool("GW4X_RadioCall",false) and (reticles[kind] or (G.Animated[kind] and cross))
  if mat and(kind~="frag"or t>=.1)then texture(mat,cx-size/2,cy-size/2,size,size) end
 end
 local indicator=GetConVar("codhud_enable_grenadeindicator")
 if indicator and not indicator:GetBool()then return end
 if CurTime()>nextScan then
  nearby=ents.FindInSphere(ply:GetPos(),250);nextScan=CurTime()+0.1
 end
 local canGrab=false
 for _,ent in ipairs(nearby) do
  if G.IsFrag(ent) and not IsValid(ent:GetParent()) then
   local grab=ply:GetPos():DistToSqr(ent:GetPos())<=80^2
   canGrab=canGrab or grab
    local delta=ply:WorldToLocal(ent:GetPos())
    local ang=math.atan2(delta.x,-delta.y)
    local x,y=cx+math.cos(ang)*150*scale,cy-math.sin(ang)*150*scale
    if CurTime()%0.6<0.4 then texture(grab and back or grenade,x-25*scale,y-25*scale,50*scale,50*scale)end
    surface.SetMaterial(pointer)
    if not pointer:IsError() then surface.DrawTexturedRectRotated(cx+math.cos(ang)*190*scale,cy-math.sin(ang)*190*scale,70*scale,35*scale,math.deg(ang)+270) end
  end
 end
 if canGrab then
  local font=GW4X.Callsign and GW4X.Callsign.Font(31*scale) or "Trebuchet24"
  local label=bindLabel()
  local phrase=GW4X.Text and GW4X.Text("Throw back") or "Throw back"
  surface.SetFont(font)
  local left=surface.GetTextSize(label);local right=surface.GetTextSize(" "..phrase)
  local x=cx-(left+right+66*scale)/2;local y=ScrH()*.72
  draw.SimpleText(label,font,x,y,Color(255,215,0,175),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  draw.SimpleText(" "..phrase,font,x+left,y,Color(255,255,255,175),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  surface.SetDrawColor(255,255,255,115);texture(prompt,x+left+right+10*scale,y-28*scale,56*scale,56*scale)
 end
end)
