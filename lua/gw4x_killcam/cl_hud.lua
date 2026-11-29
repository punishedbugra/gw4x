-- Replay the killer's HUD values through the existing MW2 renderers.
local K=GW4X.Killcam
local H={live={},frames={}}
K.HUD=H
local cross={gun=Material("mwc/crosshairs/ghosts/side_small.png","smooth"),grenade=Material("mwc/crosshairs/ghosts/m203_reticle.png","smooth"),rpg=Material("mwc/crosshairs/ghosts/flechette_reticle.png","smooth")}
local dot=Material("mwc/crosshairs/center_dot.png","smooth")
local function recording()return K.Recording() and not K.IsActive() and IsValid(LocalPlayer()) and LocalPlayer():Alive()end
function H.Weapon(ply)
 if not recording() then return end
 local w=ply:GetActiveWeapon()
 if not IsValid(w) then return end
 if w.CanDrawCrosshair and w:CanDrawCrosshair() and w.GetGhostsCrosshairType then
  local kind=w:GetGhostsCrosshairType()
  if cross[kind] then
   local aim=w:HasFlag("UsingUnderbarrel") and 0 or math.Clamp(w:GetAimDelta()*(1-w:GetTacStanceDelta()),0,1)
   local view=render.GetViewSetup()
   local color=string.ToColor(GetConVar("mgbase_hud_xhaircolor"):GetString())
   H.live.cross={kind,w:GetGhostsCrosshairSpreadRadius(ScrW(),view.fov)/ScrH(),1-aim,GetConVar("mgbase_hud_xhairdot"):GetBool(),{color.r,color.g,color.b,color.a}}
  end
 end
 local slots={}
 for _,slot in ipairs({"equipment","tactical"}) do
  slots[slot]={ply:GetNW2String("GW4X_Loadout_"..slot,""),ply:GetNW2Int("GW4X_Count_"..slot,0)}
 end
 H.live.weapon={class=w:GetClass(),clip=w:Clip1(),clip2=w:Clip2(),max=w:GetMaxClip1(),max2=w:GetMaxClip2(),
  primary=w:GetPrimaryAmmoType(),secondary=w:GetSecondaryAmmoType(),reserve=ply:GetAmmoCount(w:GetPrimaryAmmoType()),
  reserve2=ply:GetAmmoCount(w:GetSecondaryAmmoType()),akimbo=w.IsAkimbo and w:IsAkimbo() or false,
  left=w.GetAkimboClip and w:GetAkimboClip() or 0,reloading=w.HasFlag and w:HasFlag("Reloading") or w.GetAkimboReloading and w:GetAkimboReloading() or false,
  underbarrel=w.HasFlag and w:HasFlag("UsingUnderbarrel") or false,slots=slots,yaw=ply:EyeAngles().y}
end
hook.Add("PostRender","GW4X.Killcam.RecordHUD",function()
 if not recording() or CurTime()<(H.next or 0) then return end
 H.next=CurTime()+.1
 H.live={}
 H.Weapon(LocalPlayer())
 H.frames[#H.frames+1]={CurTime(),H.live}
 while #H.frames>100 do table.remove(H.frames,1) end
end)
function H.Slice(first,last)
 local out={}
 for _,frame in ipairs(H.frames) do
  if frame[1]>=first-.1 and frame[1]<=last+.05 then out[#out+1]={math.Round(frame[1]-first,3),frame[2]} end
 end
 return out
end
local function player(state)
 local w=state.weapon
 if not w then return end
 local stored=weapons.GetStored(w.class) or {}
 local weapon={GW4XReplay=true,PrintName=stored.PrintName or w.class,
  Clip1=function()return w.clip end,Clip2=function()return w.clip2 end,
  GetMaxClip1=function()return w.max end,GetMaxClip2=function()return w.max2 end,
  GetPrimaryAmmoType=function()return w.primary end,GetSecondaryAmmoType=function()return w.secondary end,
  GetPrintName=function()return stored.PrintName or w.class end,GetClass=function()return w.class end,
  IsAkimbo=function()return w.akimbo end,GetAkimboClip=function()return w.left end,
  HasFlag=function(_,flag)return flag=="Reloading" and w.reloading or flag=="UsingUnderbarrel" and w.underbarrel end}
 return {GetActiveWeapon=function()return weapon end,EyeAngles=function()return Angle(0,H.yaw or w.yaw,0) end,
  GetNW2String=function(_,name,fallback)
   if name=="GW4X_AppliedLoadoutClass" then return "replay" end
   local slot=w.slots[name:gsub("GW4X_Loadout_","")];return slot and slot[1] or fallback
  end,
  GetNW2Int=function(_,name,fallback)local slot=w.slots[name:gsub("GW4X_Count_","")];return slot and slot[2] or fallback end,
  GetAmmoCount=function(_,kind)return kind==w.primary and w.reserve or kind==w.secondary and w.reserve2 or 0 end}
end
function H.Draw(s)
 local frames=s.detailData and s.detailData.hud
 if not frames or #frames==0 then return end
 local a,b,t=K.Sample(frames,s.clock+K.DetailLead-s.clip.death)
 if not a then return end
 local state=a[2]
 H.yaw=state.weapon and state.weapon.yaw
 if state.weapon and b[2].weapon then H.yaw=LerpAngle(t,Angle(0,state.weapon.yaw,0),Angle(0,b[2].weapon.yaw,0)).y end
 local hud=CoDHUD and CoDHUD.mw2
 if not hud then return end
 if H.proxyFrame~=a then H.proxyFrame=a;H.proxy=player(state) end
 local config=CoDHUD.WeaponHUD
 if H.proxy and config then hud.WeaponInfo(config.mask,config.config,H.proxy,state.weapon) end
 local c=state.cross
 if c and not K.ProjectileActive(s) then
  local x,y=ScrW()/2,ScrH()/2
  local size=(c[1]=="gun" and 8 or c[1]=="grenade" and 128 or 32)*ScrH()/480
  local color=c[5]
  surface.SetMaterial(cross[c[1]]);surface.SetDrawColor(color[1],color[2],color[3],255*c[3])
  if c[1]=="gun" then
   local gap=c[2]*ScrH()+size/2
   for i=0,3 do local r=math.rad(i*90);surface.DrawTexturedRectRotated(x+math.sin(r)*gap,y-math.cos(r)*gap,size,size,(360-i*90)%360) end
   if c[4] then local ds=32*ScrH()/1080;surface.SetMaterial(dot);surface.DrawTexturedRect(x-ds/2,y-ds/2,ds,ds) end
  else surface.DrawTexturedRect(x-size/2,y-size/2,size,size) end
 end
end
hook.Add("PostCleanupMap","GW4X.Killcam.ClearHUD",function()H.frames={};H.live={} end)
