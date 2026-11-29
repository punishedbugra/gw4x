GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- Ground-weapon swapping integrated into GW4X, with pickup confirmation before drop.
if SERVER then AddCSLuaFile() end
local ACTIONS = GW4X.LoadoutActions
local RANGE = 80
local protected = { weapon_physgun = true, weapon_physcannon = true, gmod_tool = true, gmod_camera = true }

-- Retire the supplied standalone addon's hooks if it is still mounted.
local function retireLegacy()
 for _, entry in ipairs({
 { "PlayerCanPickupWeapon", "wpnswap_block_auto_pickup" },
 { "AllowPlayerPickup", "wpnswap_block_grab" },
 { "KeyPress", "wpnswap_do_swap" },
 { "HUDPaint", "wpnswap_draw_prompt" }
 }) do hook.Remove(entry[1], entry[2]) end
end
retireLegacy()
hook.Add("InitPostEntity", "GW4X.Swap.RetireStandalone", retireLegacy)
hook.Add("OnReloaded", "GW4X.Swap.RetireStandalone", retireLegacy)

local function findWeapon(ply)
 local nearest, distance = nil, RANGE * RANGE
 local origin = ply:GetPos()
 for _, weapon in ipairs(ents.FindInSphere(origin, RANGE)) do
  if IsValid(weapon) and weapon:IsWeapon() and not IsValid(weapon:GetOwner())
   and weapon:GetClass() ~= "weapon_frag" and not protected[weapon:GetClass()] and not ACTIONS.IsEquipment(weapon)
   and not ply:HasWeapon(weapon:GetClass()) then
   local candidateDistance = origin:DistToSqr(weapon:GetPos())
   if candidateDistance < distance then nearest, distance = weapon, candidateDistance end
  end
 end
 return nearest
end
ACTIONS.FindSwapWeapon = findWeapon
local function findKnife(ply)
 if ply:GetNW2String("GW4X_Loadout_equipment","")~="throwing_knife" or GW4X.Loadouts.GetEquipmentCount(ply,"equipment")>0 then return end
 for _,ent in ipairs(ents.FindInSphere(ply:GetPos(),80)) do
  if ent:GetClass()=="gw4x_equipment_projectile" and ent:GetEquipmentKind()=="throwing_knife"
   and ent:GetNW2Bool("GW4X_Stuck",false) then
   local trace=util.TraceLine({start=ply:GetShootPos(),endpos=ent:GetPos(),filter=ply})
   if not trace.Hit or trace.Entity==ent then return ent end
  end
 end
end

local function findInsertion(ply)
 local origin=ply:GetPos()
 local nearest,owner,distance=nil,nil,GW4X.Loadouts.InsertionUseRange^2
 for _,ent in ipairs(ents.FindByClass("gw4x_equipment_projectile")) do
  if not IsValid(ent) then continue end
  local candidateDistance=origin:DistToSqr(ent:GetPos())
  if candidateDistance<=distance then
   local candidateOwner=GW4X.Loadouts.InsertionOwnerForUse(ply,ent)
   if IsValid(candidateOwner) then nearest,owner,distance=ent,candidateOwner,candidateDistance end
  end
 end
 return nearest,owner
end

if SERVER then
 hook.Add("PlayerCanPickupWeapon", "GW4X.Swap.Pickup", function(ply, weapon)
  if weapon:GetClass() == "weapon_frag" then return false end
  if ACTIONS.IsEquipment(weapon) then
   local session = ply.GW4XEquipmentSession
   if not session or weapon:GetClass() ~= session.class then return false end
   return
  end
  if ply:GetNW2String("GW4X_AppliedLoadoutClass", "") == "" then return end
  if ply.GW4XSwapPickup == weapon or protected[weapon:GetClass()] then return end
  if weapon.GW4XSwapDropper == ply and CurTime() < (weapon.GW4XSwapDropUntil or 0) then return false end
  if ply:HasWeapon(weapon:GetClass()) then return end
  -- Player:Give also passes through this hook; newly created loadout guns pass.
  if CurTime() - weapon:GetCreationTime() < 0.1 then return end
  return false
 end)

 hook.Add("AllowPlayerPickup", "GW4X.Swap.PreventGrab", function(ply)
  if CurTime() < (ply.GW4XSwapNextGrab or 0) then return false end
 end)

 hook.Add("KeyPress", "GW4X.Swap.Use", function(ply, key)
  if key ~= IN_USE or not IsValid(ply) or not ply:Alive() or ply:InVehicle() or GW4X.Rules.CountdownLocked() then return end
  if ply:GetNW2Bool("IW4LastStand", false) then return end
  if ply.GW4XEquipmentSession or IsValid(ply:GetNW2Entity("GW4X_StreakView")) then return end
  local insertion=findInsertion(ply)
  if IsValid(insertion) then insertion:Use(ply);return end
  if CurTime() < (ply.GW4XSwapAfter or 0) then return end
  local knife=findKnife(ply)
  if IsValid(knife) then knife:Use(ply);return end
  local target = findWeapon(ply)
  if not IsValid(target) then return end
  ply.GW4XSwapAfter = CurTime() + 0.35
  local reserve = target.IW4Stock
  local previous = ply:GetActiveWeapon()
  local targetPos, targetAngles, targetClass = target:GetPos(), target:GetAngles(), target:GetClass()
  ply.GW4XSwapPickup = target
  local allowed = hook.Run("PlayerCanPickupWeapon", ply, target) ~= false
  local picked = allowed and ply:PickupWeapon(target)
  ply.GW4XSwapPickup = nil
  if not picked or not ply:HasWeapon(targetClass) then return end
  if reserve ~= nil then
   target.IW4Stock = nil
   target:SetNW2Bool("IW4Dropped", false)
   if reserve > 0 then ply:GiveAmmo(reserve,target:GetPrimaryAmmoType(),true) end
  end
  ply.GW4XSwapNextGrab = CurTime() + 0.5
  if IsValid(previous) and not protected[previous:GetClass()] and not ACTIONS.IsEquipment(previous) then
   previous.GW4XSwapDropper = ply
   previous.GW4XSwapDropUntil = CurTime() + 0.8
   ply:DropWeapon(previous)
   if IsValid(previous) and previous:GetOwner() ~= ply then
    previous:SetPos(targetPos)
    previous:SetAngles(targetAngles)
    local phys = previous:GetPhysicsObject()
    if IsValid(phys) then
     phys:SetVelocityInstantaneous(Vector(0, 0, 0))
     phys:AddAngleVelocity(-phys:GetAngleVelocity())
    end
   end
  end
  timer.Simple(0, function()
   if IsValid(ply) and ply:Alive() and ply:HasWeapon(targetClass) and not ply.GW4XEquipmentSession then
    ply:SelectWeapon(targetClass)
   end
  end)
 end)
 return
end

local nextScan, nearby, insertion, insertionOwner = 0, nil, nil, nil
local knifeIcon=Material("gw4x/deaths/death_impale.png","smooth")
local genericIcon = surface.GetTextureID("weapons/swep")
GW4X.CreateFont("GW4XSwapPrompt", { font = "Conduit ITC", size = 28, weight = 400, antialias = true })
local function drawPrompt(segments,x,y,font)
 font=font or "GW4XSwapPrompt"
 surface.SetFont(font)
 local width=0
 for _,segment in ipairs(segments)do width=width+surface.GetTextSize(segment[1])end
 x=x-width/2
 for _,segment in ipairs(segments)do
  draw.SimpleText(segment[1],font,x+1,y+1,Color(0,0,0,200),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  draw.SimpleText(segment[1],font,x,y,segment[2],TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  x=x+surface.GetTextSize(segment[1])
 end
end
ACTIONS.DrawPrompt=drawPrompt
function ACTIONS.UseKeyLabel()
 local custom=GetConVar("gw4x_control_use")
 if custom and custom:GetInt()>=0 then
  return string.upper(input.GetKeyName(custom:GetInt()) or GW4X.Text("Unbound"))
 end
 return string.upper(input.LookupBinding("+use",true) or "E")
end
local function drawInsertionPrompt(own)
 local template=GW4X.Text(own and "gw4x.insertion.pickup" or "gw4x.insertion.smash")
 local first,last=template:find("{key}",1,true)
 if not first then return end
 drawPrompt({{template:sub(1,first-1),color_white},{ACTIONS.UseKeyLabel(),Color(255,220,0)},
  {template:sub(last+1),color_white}},ScrW()/2,ScrH()*.6)
end
hook.Remove("HUDPaint","GW4X.Equipment.InsertionPrompt")
hook.Add("HUDPaint", "GW4X.Swap.Prompt", function()
 if GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
 if not ACTIONS.CanUse() then return end
 local ply=LocalPlayer()
 local now=RealTime()
 if now>=nextScan then
  insertion,insertionOwner=findInsertion(ply)
  nearby=not IsValid(insertion) and (findKnife(ply) or findWeapon(ply)) or nil
  nextScan=now+.1
 end
 if IsValid(insertion) and IsValid(insertionOwner) then
  if not ACTIONS.IsEquipment(ply:GetActiveWeapon()) and hook.Run("HUDShouldDraw","GW4XTacticalInsertion")~=false then
   drawInsertionPrompt(insertionOwner==ply)
  end
  return
 end
 if not IsValid(nearby) or hook.Run("HUDShouldDraw","GW4XWeaponSwap")==false then return end
 local knife=nearby:GetClass()=="gw4x_equipment_projectile"
 local name = knife and GW4X.Text("Throwing Knife") or nearby:GetPrintName()
 if string.sub(name, 1, 1) == "#" then name = language.GetPhrase(string.sub(name, 2)) end
 local key = ACTIONS.UseKeyLabel()
 local width, height = ScrW(), ScrH()
 local T=GW4X.Text or function(v)return v end
 local template=T(knife and "gw4x.knife.pickup" or "gw4x.swap.prompt")
 if template=="gw4x.swap.prompt"then template="Press {key} to swap for {weapon}"end
 template=string.gsub(template,"{weapon}",function()return name end)
 local first,last=string.find(template,"{key}",1,true)
 if not first then first,last=1,0 end
 drawPrompt({{string.sub(template,1,first-1),Color(255,255,255,255)},
  {key,Color(255,220,0,255)},{string.sub(template,last+1),Color(255,255,255,255)}},width/2,height*0.6)
 if knife then
  surface.SetMaterial(knifeIcon);surface.SetDrawColor(255,255,255,255)
  surface.DrawTexturedRect(width/2-32,height*.6+12,64,64)
  return
 end
 -- Same icon and orientation as the killfeed; the weapon-select art is only a fallback.
 local class = nearby:GetClass()
 local iconWidth = CoDHUD.DrawKillfeedIcon and killicon.Exists(class) and killicon.GetSize(class)
 if iconWidth then
  CoDHUD.DrawKillfeedIcon(width / 2 - iconWidth / 2, height * .6 + 10, class, 255, iconWidth)
  return
 end
 local icon = nearby.WepSelectIcon
 if (isnumber(icon) and icon > 0 and icon ~= genericIcon) or (type(icon) == "IMaterial" and not icon:IsError()) then
  if isnumber(icon) then surface.SetTexture(icon) else surface.SetMaterial(icon) end
  surface.SetDrawColor(255, 255, 255, 255)
  surface.DrawTexturedRect(width / 2 - 78, height * .6 + 8, 156, 96)
 end
end)
