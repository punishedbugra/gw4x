local K,VO=GW4X.Killstreaks,GW4X.Battlechatter
if CoDHUD_Presentation then CoDHUD_Presentation:Release("killstreak") end
if K.Cabin then K.Cabin:Stop();K.Cabin=nil end
K.Binding=CreateClientConVar("gw4x_bind_killstreak",tostring(KEY_4),true,false,"Activate the selected GW4X killstreak.",0,BUTTON_CODE_LAST)
function K.SetBinding(code)if code>=0 and code<=BUTTON_CODE_LAST then RunConsoleCommand("gw4x_bind_killstreak",tostring(code))end end
local factions={"rangers","taskforce141","seals","ussr","arab","militia"}
local dpadIcons,earnedNotices,lastQueue,available={},{}, "", {}
local earned
local dpad={uav="ks_uav",care_package="care_package",counter_uav="counter_uav",sentry_gun="sentry_gun",
 predator_missile="hellfire_missile",precision_airstrike="precision_airstrike",harrier_strike="harrier",
 attack_helicopter="helicoptor_support",emergency_airdrop="emergency_airdrop",pave_low="pavelow",
 stealth_bomber="stealth_bomber",chopper_gunner="cobra_gunner",ac130="ks_ac130",emp="emp",tactical_nuke="nuke"}
local held,cycled=false,false
local previousNuke=0
local previousNukeSecond=0
local lastNukeBlast=0
local function hidden()
 local ply=LocalPlayer()
 return not IsValid(ply)or not ply:Alive()and not IsValid(ply:GetNW2Entity("GW4X_StreakView"))or GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen()
  or GW4X.MenuScene and GW4X.MenuScene.IsActive()or GW4X.Killcam and GW4X.Killcam.IsActive()
end
local function audio()
 local cv=GetConVar("codhud_quickdisable_audio");return not(cv and cv:GetBool())
end
K.SupportAudioEnabled=audio
function K.ActiveOptics()
 if hidden() or gui.IsGameUIVisible() then return end
 local view=LocalPlayer():GetNW2Entity("GW4X_StreakView")
 if not IsValid(view) or CurTime()<LocalPlayer():GetNW2Float("GW4X_StreakEntryAt",0) then return end
 local id=view:GetNW2String("GW4X_Reward","")
 if K.IsCrewed(K.ByID[id]) or id=="predator_missile" then return view,id end
end
function K.ActiveCrewed()
 local view,id=K.ActiveOptics()
 if K.IsCrewed(K.ByID[id]) then return view,id end
end
function K.ActiveGunship()
 local view,id=K.ActiveOptics()
 if id=="ac130" then return view end
end
local routedView,routedInput,nextInput
local thermalPress
local crewInput=K.CrewInput
K.BlackHot=false
function K.RouteGunshipInput(cmd)
 local ply=LocalPlayer()
 local ent=IsValid(ply) and ply:GetNW2Entity("GW4X_StreakView")
 local d=IsValid(ent) and K.ByID[ent:GetNW2String("GW4X_Reward","")]
 if not K.IsCrewed(d) then
  routedView,routedInput=nil,nil
  thermalPress=nil
  K.BlackHot=false
  return
 end
 local buttons=0
 if K.ActiveCrewed() and not vgui.CursorVisible() and not IsValid(vgui.GetKeyboardFocus()) then
  if cmd:KeyDown(IN_ATTACK) then buttons=bit.bor(buttons,crewInput.fire) end
  if cmd:KeyDown(IN_USE) then buttons=bit.bor(buttons,crewInput.exit) end
 end
 if routedView~=ent then thermalPress=nil;K.BlackHot=false end
 if bit.band(buttons,crewInput.exit)~=0 then
  thermalPress=thermalPress or RealTime()
 elseif thermalPress then
  if RealTime()-thermalPress<.35 and K.ActiveCrewed() then
   K.BlackHot=not K.BlackHot
   if audio() then surface.PlaySound(K.SupportSoundPath.."elm_ac130_beeps7.wav") end
  end
  thermalPress=nil
 end
 local now=RealTime()
 if routedView~=ent or routedInput~=buttons or now>=nextInput then
  routedView,routedInput,nextInput=ent,buttons,now+.25
  net.Start("GW4X_AC130Input");net.WriteEntity(ent);net.WriteUInt(buttons,crewInput.bits);net.SendToServer()
 end
 cmd:SetButtons(bit.band(cmd:GetButtons(),IN_SCORE))
 cmd:ClearMovement();cmd:SetImpulse(0);cmd:SetMouseWheel(0)
 return true
end
local function cycleKey(binding,fallback)
 local key=input.LookupBinding(binding,true)
 local code=key and input.GetKeyCode(key)
 return code and code>0 and code or fallback
end
local cycleView,slotOneHeld,slotTwoHeld
hook.Add("Think","GW4X.AC130.WeaponCycle",function()
 local aircraft=K.ActiveGunship()
 if not IsValid(aircraft) then cycleView=nil;return end
 local one=input.IsButtonDown(cycleKey("slot1",KEY_1))
 local two=input.IsButtonDown(cycleKey("slot2",KEY_2))
 if IsValid(aircraft) and cycleView==aircraft and not vgui.CursorVisible() and not IsValid(vgui.GetKeyboardFocus())
  and ((one and not slotOneHeld) or (two and not slotTwoHeld)) then
  net.Start("GW4X_AC130Cycle")
  net.WriteEntity(aircraft)
  net.SendToServer()
 end
 cycleView,slotOneHeld,slotTwoHeld=aircraft,one,two
end)
hook.Add("PlayerSwitchWeapon","GW4X.AC130.LocalWeapons",function(ply)
 local view=ply:GetNW2Entity("GW4X_StreakView")
 if IsValid(view) and K.IsCrewed(K.ByID[view:GetNW2String("GW4X_Reward","")]) then return true end
end)
local function canUse()return not hidden()and not GW4X.Rules.CountdownLocked()and not vgui.CursorVisible()and not IsValid(vgui.GetKeyboardFocus())and not gui.IsGameUIVisible()end
local function placingSentry(ply)
 return IsValid(ply) and ply:Alive() and not ply:GetNW2Bool("IW4LastStand",false) and ply:GetNW2Bool("GW4X_SentryPlacing",false)
end
local placementArmed,placementHeld,placementGhost
function K.RouteSentryPlacement(cmd)
 if not placingSentry(LocalPlayer()) then
  placementArmed,placementHeld=false,false
  return
 end
 local fire,cancel=cmd:KeyDown(IN_ATTACK),cmd:KeyDown(IN_ATTACK2)
 cmd:RemoveKey(IN_ATTACK);cmd:RemoveKey(IN_ATTACK2)
 local down=fire or cancel
 if not down then
  placementArmed=true
 elseif placementArmed and not placementHeld and canUse() then
  net.Start("GW4X_SentryPlacement");net.WriteBool(not cancel);net.SendToServer()
 end
 placementHeld=down
end
local function clearPlacementGhost()
 if IsValid(placementGhost) then placementGhost:Remove() end
 placementGhost=nil
end
local previewMaterial=Material("models/debug/debugwhite")
hook.Add("PostDrawTranslucentRenderables","GW4X.Sentry.Placement",function(depth,_,sky3D)
 local ply=LocalPlayer()
 if depth or sky3D or not placingSentry(ply) or not canUse()
  or GW4X.TacticalMap and GW4X.TacticalMap.IsCapturing() then return end
 if not IsValid(placementGhost) then
  placementGhost=ClientsideModel(K.SentryModel,RENDERGROUP_TRANSLUCENT)
  if not IsValid(placementGhost) then return end
  placementGhost:SetNoDraw(true)
  local head=placementGhost:LookupBone("mg01")
  if head then placementGhost:ManipulateBoneAngles(head,Angle(-78,0,0)) end
 end
 local pos,heading,valid=K.SentrySpot(ply)
 valid=valid and not K.Effect(ply,"emp")
 placementGhost:SetPos(pos);placementGhost:SetAngles(heading)
 placementGhost:SetupBones()
 render.MaterialOverride(previewMaterial)
 render.SuppressEngineLighting(true)
 render.SetColorModulation(1,valid and .88 or .13,valid and .08 or .1)
 render.SetBlend(.48)
 placementGhost:DrawModel()
 render.SetBlend(1)
 render.SetColorModulation(1,1,1)
 render.SuppressEngineLighting(false)
 render.MaterialOverride(nil)
end)
hook.Add("PostCleanupMap","GW4X.Sentry.Placement",clearPlacementGhost)
hook.Add("ShutDown","GW4X.Sentry.Placement",clearPlacementGhost)
function VO.PlayKillstreakLine(faction,id,phase,variant)
 local row=VO.KillstreakSounds[faction]and VO.KillstreakSounds[faction][id]
 local path=row and row[phase]and row[phase][variant]
 if not path or hidden()or not audio()then return end
 if CoDHUD_PlayAnnouncerSound then CoDHUD_PlayAnnouncerSound(path,false,1)end
end
net.Receive("GW4X_AirspaceCrowded",function()
 if GW4X.Notices then GW4X.Notices.Show("Airspace is too crowded",true) end
end)
local function announceEarned(notice)
 if audio() then surface.PlaySound("gw4x/killstreaks/mp_killstrk_"..notice.definition.sound..".wav") end
 VO.PlayKillstreakLine(notice.faction,notice.definition.id,"achieve",notice.variant)
end
net.Receive("GW4X_StreakNotice",function()
 local d=K.Definitions[net.ReadUInt(4)];local faction=factions[net.ReadUInt(3)]
 local phase=net.ReadUInt(2);local variant=net.ReadUInt(1)+1
 if not d then return end
 if phase==0 then
  local notice={definition=d,kills=net.ReadUInt(8),received=CurTime(),faction=faction,variant=variant}
  -- Like the multikill medals: a newer streak fast-skips the one on screen and any still waiting.
  -- Skipped ones keep only their sound and announcer line.
  if earned then earned.untilAt=math.min(earned.untilAt,CurTime()+.15) end
  for _,old in ipairs(earnedNotices) do if CurTime()-old.received<=12 then announceEarned(old) end end
  earnedNotices={notice}
 else
  VO.PlayKillstreakLine(faction,d.id,phase==1 and "use" or "enemy",variant)
 end
end)
net.Receive("GW4X_StreakFeed",function()
 local format=K.FeedFormats[net.ReadUInt(4)]
 if not format or not CoDHUD_AddKillstreakFeedMessage then return end
 local args={}
 if format[2] then args[#args+1]=net.ReadString() end
 if format[3] then args[#args+1]=net.ReadUInt(8) end
 CoDHUD_AddKillstreakFeedMessage(string.format(GW4X.Text(format[1]),unpack(args)))
end)

local function clearEarnedNotice()
 earned=nil
 if CoDHUD_Presentation then CoDHUD_Presentation:Release("killstreak") end
end
hook.Add("PostCleanupMap","GW4X.Killstreak.ClearNotices",function()
 clearEarnedNotice()
 earnedNotices={}
end)
local function send(cycle)
 if not canUse()or not K.Enabled()then return end
 net.Start("GW4X_StreakUse");net.WriteBool(cycle);net.SendToServer()
end
concommand.Add("+gw4x_killstreak",function()send(false)end)
concommand.Add("-gw4x_killstreak",function()end)
concommand.Add("gw4x_killstreak_next",function()send(true)end)
hook.Add("Think","GW4X.Killstreak.Key",function()
 local ply=LocalPlayer()
 if not placingSentry(ply) then
  placementArmed,placementHeld=false,false
  if IsValid(placementGhost) then clearPlacementGhost() end
 end
 if earned and CurTime()>=earned.untilAt then clearEarnedNotice() end
 local nuke=GetGlobalFloat("GW4X_NukeAt",0)
 local nukeSecond=math.max(0,math.ceil(nuke-CurTime()))
 if nukeSecond>0 and (nuke~=previousNuke or nukeSecond~=previousNukeSecond)
  and audio() and not (GW4X.MenuScene and GW4X.MenuScene.IsActive()) then
  if nuke~=previousNuke then surface.PlaySound(K.SupportSoundPath.."incoming_mp_nuke1.wav") end
  surface.PlaySound("gw4x/killstreaks/ui_mp_nukebomb_v2.wav")
  surface.PlaySound(K.SupportSoundPath.."ui_suitcase_bomb_counter.wav")
 end
 local blast=GetGlobalFloat("GW4X_NukeBlastAt",0)
 if blast~=lastNukeBlast then
  lastNukeBlast=blast
  if blast>0 and CurTime()-blast<1 and IsValid(ply) then
   ply:ScreenFade(SCREENFADE.IN,Color(255,255,255),3,1)
   if audio() then
    surface.PlaySound("gw4x/killstreaks/tactical_nuke_explosion.wav") -- airlift_nuclear_exp
    -- The 30 s aftermath picks up as the 9.46 s explosion ends.
    timer.Simple(9.46,function()if audio() then surface.PlaySound("gw4x/killstreaks/airlift_nuclear_aftmath.wav") end end)
   end
  end
 end
 previousNuke=nuke
 previousNukeSecond=nukeSecond
 local allowed=canUse()
 local down=allowed and K.Binding:GetInt()>0 and input.IsButtonDown(K.Binding:GetInt())
 if down and not held then cycled=false end
 if held and not down and allowed and not cycled then send(false)end
 held=down
end)
hook.Add("ShutDown","GW4X.Killstreak.StopCabin",function()if K.Cabin then K.Cabin:Stop();K.Cabin=nil end end)
hook.Add("PlayerBindPress","GW4X.Killstreak.Cycle",function(_,bind,pressed,code)
 if code==K.Binding:GetInt()and code>0 and canUse()then return true end
 if pressed and held and(bind=="invnext"or bind=="invprev")then cycled=true;send(true);return true end
end)
local zoomAircraft,zoomCannon,zoomFrom,zoomTo,zoomFov
hook.Add("DrawOverlay","GW4X.Killstreak.EntryFade",function()
 if hidden() or gui.IsGameUIVisible() then return end
 local switchAt=LocalPlayer():GetNW2Float("GW4X_StreakEntryAt",0)
 if switchAt<=0 then return end
 local elapsed=CurTime()-switchAt
 local alpha=1-math.abs(elapsed)/(elapsed<0 and K.CrewEntryFade or .34)
 if alpha<=0 then return end
 surface.SetDrawColor(0,0,0,math.Clamp(alpha,0,1)*255)
 surface.DrawRect(0,0,ScrW(),ScrH())
end)

-- The AC-130 circles, so keep the crosshair pinned to the ground point the crew is looking at.
-- The point is only re-traced when the mouse moves; otherwise it stays fixed, so the view can't jitter.
local gunshipEye,lockAngles
hook.Add("CreateMove","GW4X.Gunship.GroundLock",function(cmd)
 local ent=K.ActiveGunship()
 if not ent then gunshipEye,lockAngles,K.GunshipLockPoint=nil,nil,nil;return end
 local eye=K.GunshipEye(ent)
 local angles=K.ControlAngles(LocalPlayer(),ent,cmd:GetViewAngles())
 cmd:SetViewAngles(angles)
 if not K.GunshipLockPoint or not lockAngles or math.abs(math.AngleDifference(angles.p,lockAngles.p))>.001
  or math.abs(math.AngleDifference(angles.y,lockAngles.y))>.001 then
  local from=gunshipEye or eye
  local tr=K.AirTrace({start=from,endpos=from+angles:Forward()*32768,mask=MASK_SOLID_BRUSHONLY})
  K.GunshipLockPoint=tr.Hit and not tr.AllSolid and not tr.HitSky and tr.HitPos or nil
 end
 if K.GunshipLockPoint then
  angles=(K.GunshipLockPoint-eye):Angle();angles.r=0
  cmd:SetViewAngles(angles)
 end
 gunshipEye,lockAngles=eye,angles
end)

hook.Add("CalcView","GW4X.Killstreak.Camera",function(ply,_,angles)
 local ent=ply:GetNW2Entity("GW4X_StreakView")
 if not IsValid(ent)or GW4X.Killcam and GW4X.Killcam.IsActive()then zoomAircraft=nil;return end
 if CurTime()<ply:GetNW2Float("GW4X_StreakEntryAt",0) then return end
 local id=ent:GetNW2String("GW4X_Reward","")
 local d=K.ByID[id]
 if K.IsChopperGunner(d) then
  -- A small kick for every cannon round.
  local view=K.ControlAngles(ply,ent,angles)
  local since=CurTime()-(K.GunnerShotAt or 0)
  if since<.15 then
   local kick=(1-since/.15)*.45
   view=view+Angle(math.sin(since*190)*kick,math.sin(since*230)*kick*.6,0)
  end
  return {origin=K.GunshipEye(ent),angles=view,fov=75,znear=4,drawviewer=true}
 elseif K.IsCrewed(d) then
  local cannon=ent:GetCannonIndex()
  local gun=K.AC130Guns[cannon] or K.AC130Guns[1]
  if ent~=zoomAircraft or cannon~=zoomCannon then
   zoomFrom=ent==zoomAircraft and zoomFov or gun.fov
   zoomAircraft,zoomCannon,zoomTo=ent,cannon,gun.fov
   ent.GW4XZoomStarted=RealTime()
  end
  local zoom=math.Clamp((RealTime()-ent.GW4XZoomStarted)/.16,0,1)
  zoomFov=Lerp(zoom,zoomFrom,zoomTo)
  -- Aim from this frame's interpolated eye at the locked point, so the orbit itself never shakes the image.
  local origin=K.GunshipEye(ent)
  if id=="ac130" and K.GunshipLockPoint then angles=(K.GunshipLockPoint-origin):Angle();angles.r=0 end
  return {origin=origin,angles=K.ControlAngles(ply,ent,angles),fov=zoomFov,znear=4,drawviewer=true}
 end
 local view=K.ControlAngles(ply,ent,angles)
 local boostedAt=id=="predator_missile" and ent:GetNW2Float("GW4X_PredatorBoostAt",0) or 0
 if boostedAt>0 then
  local elapsed=math.max(0,CurTime()-boostedAt)
  local strength=Lerp(math.Clamp(elapsed/.3,0,1),.34,.22)
  view=view+Angle(math.sin(elapsed*72)*strength,math.sin(elapsed*97)*strength*.6,math.sin(elapsed*83)*strength*.45)
 end
 return {origin=ent:GetPos(),angles=view,fov=75,znear=4,drawviewer=true}
end)
hook.Add("PreDrawViewModel","GW4X.Killstreak.NoViewmodel",function(_,ply)
 if K.ClaimedCrate(ply) then return true end
 if IsValid(ply) and IsValid(ply:GetNW2Entity("GW4X_StreakView")) and CurTime()>=ply:GetNW2Float("GW4X_StreakEntryAt",0) then
  return true
 end
end)
hook.Add("PreDrawPlayerHands","GW4X.Crate.Holster",function(_,_,ply)
 if K.ClaimedCrate(ply) then return true end
end)
hook.Add("SetupMove","GW4X.Killstreak.Prediction",function(ply,move)
 if not IsValid(ply:GetNW2Entity("GW4X_StreakView")) then return end
 move:SetForwardSpeed(0);move:SetSideSpeed(0);move:SetUpSpeed(0)
 move:SetButtons(K.HeldStance(ply,move:GetButtons()))
end)
local function drawDpadIcon(id,x,y,size)
 local icon=dpadIcons[id]
 if not icon then
  local material=Material("gw4x/pausemenu/callingcards/original/dpad_"..dpad[id]..".png","smooth")
  local rows=(id=="attack_helicopter"or id=="pave_low"or id=="chopper_gunner")and 2 or 4
  icon={material=material,rows=rows,du=.5/material:Width(),dv=.5/material:Height()}
  dpadIcons[id]=icon
 end
 local rows,du,dv=icon.rows,icon.du,icon.dv
 local frame=math.floor(CurTime()*12)%(8*rows)
 local u,v=frame%8/8,math.floor(frame/8)/rows
 surface.SetMaterial(icon.material)
 surface.SetDrawColor(255,255,255,235)
 surface.DrawTexturedRectUV(x,y,size,size,u+du,v+dv,u+1/8-du,v+1/rows-dv)
end
local function placementKey(convar,bind,fallback)
 local cv=GetConVar(convar)
 local key=cv and cv:GetInt()>=0 and input.GetKeyName(cv:GetInt()) or input.LookupBinding(bind)
 return string.upper(key or fallback)
end
local crateIcons={
 ammo="care_package",uav="uav",counter_uav="counter_uav",sentry_gun="airdrop_sentry",
 predator_missile="predator_missile",precision_airstrike="precision_airstrike",harrier_strike="harrier_strike",
 attack_helicopter="heli_support",pave_low="heli_flares",stealth_bomber="stealth_bomber",
 chopper_gunner="cobra_gunner",ac130="ac130",emp="emp",tactical_nuke="nuke"
}
for id,name in pairs(crateIcons) do
 crateIcons[id]=Material(K.SupportMaterialPath.."specialty_"..name.."_crate.png","smooth")
end

function K.DrawAvailable(x,y,size)
 if hidden()or not K.Enabled()or GW4X.Rules and GW4X.Rules.HideHUD()then return end
 local ply=LocalPlayer()
 local raw=ply:GetNW2String("GW4X_StreakQueue","")
 if raw~=lastQueue then available=string.Explode(",",raw);lastQueue=raw end
 local d=K.ByID[available[1]]
 if d then
  drawDpadIcon(d.id,x,y,size)
  local key=string.upper(input.GetKeyName(K.Binding:GetInt())or "")
  draw.SimpleTextOutlined(key,GW4X.Callsign.Font(size*.29),x+size*.44,y+size*.71,Color(255,220,0),
   TEXT_ALIGN_CENTER,TEXT_ALIGN_TOP,1,Color(43,36,11))
 end
end
local crateObjectivePointer=Material(K.SupportMaterialPath.."offscreenobjectivepointer.png","smooth")
local crateFallback=crateIcons.ammo
crateIcons.ammo=Material(K.SupportMaterialPath.."waypoint_ammo_friendly.png","smooth")
function K.DrawCrateObjectives(ply,w,h,scale)
 if not K.MapEntities or K.ActiveOptics() or K.IsAirSupportTargetOpen and K.IsAirSupportTargetOpen() then return end
 local cx,cy=w*.5,h*.5
 local view=ply:EyeAngles()
 local origin=ply:EyePos()
 -- MW2 keeps the pointer on a wide oval around the screen edge, not a circle.
 local rx,ry=cx-31*scale,cy-45*scale
 for _,crate in ipairs(K.MapEntities()) do
  if not IsValid(crate) or crate:GetClass()~="gw4x_streak_crate" or crate:GetNW2Bool("GW4X_CrateHanging") then continue end
  local owner=K.OwnerOf(crate)
  local friendly=owner==ply or IsValid(owner) and CoDHUD.Factions.Relation(ply,owner)=="friendly"
  local point=crate:GetPos()+Vector(0,0,crate:OBBMaxs().z+10)
  if not friendly then
   local trace=util.TraceLine({start=origin,endpos=point,filter={ply,crate},mask=MASK_SOLID_BRUSHONLY})
   if trace.Hit then continue end
  end
  local screen=point:ToScreen()
  local delta=point-origin
  local dx,dy=screen.x-cx,screen.y-cy
  local front=view:Forward():Dot(delta)>0
  local onScreen=front and screen.visible and (dx/rx)^2+(dy/ry)^2<=1
  local x,y=screen.x,screen.y
  if not onScreen then
   if not front then
    dx,dy=view:Right():Dot(delta),-view:Up():Dot(delta)
    if dx*dx+dy*dy<1 then dy=1 end
   end
   local length=math.sqrt(dx*dx+dy*dy)
   dx,dy=dx/length,dy/length
   local edge=1/math.sqrt((dx/rx)^2+(dy/ry)^2)
   x,y=cx+dx*edge,cy+dy*edge
   surface.SetMaterial(crateObjectivePointer)
   surface.SetDrawColor(255,255,255,255)
   surface.DrawTexturedRectRotated(x,y,40*scale,20*scale,math.deg(math.atan2(-dx,-dy)))
   x,y=x-dx*37*scale,y-dy*37*scale
  end
  local icon=crateIcons[crate:GetNW2String("GW4X_CrateReward","")] or crateFallback
  if icon:IsError() then continue end
  local size=(onScreen and 70 or 64)*scale
  local width,height=icon:Width(),icon:Height()
  local fit=size/math.max(1,width,height)
  width,height=width*fit,height*fit
  surface.SetMaterial(icon)
  surface.SetDrawColor(255,255,255,235)
  surface.DrawTexturedRect(x-width*.5,y-height*.5,width,height)
 end
end

hook.Add("HUDPaint","GW4X.Killstreak.HUD",function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
 if hidden()or not K.Enabled()or GW4X.Rules and GW4X.Rules.HideHUD()then return end
 local ply=LocalPlayer()
 local w,h=ScrW(),ScrH()
 local scale=h/1080
 local now=CurTime()
 if placingSentry(ply) then
  local place=placementKey("gw4x_control_attack","+attack","MOUSE1")
  local yellow=Color(255,220,0)
  GW4X.LoadoutActions.DrawPrompt({{GW4X.Text("Press").." ",color_white},{place,yellow},
   {" "..GW4X.Text("to place the turret."),color_white}},w/2,h*.7,GW4X.Callsign.Font(31*scale))
 end
 if not K.ActiveOptics() and not (K.IsAirSupportTargetOpen and K.IsAirSupportTargetOpen()) then
  if earned and now>=earned.untilAt then clearEarnedNotice() end
  while not earned and #earnedNotices>0 do
   local notice=earnedNotices[1]
   if now-notice.received>12 then
    table.remove(earnedNotices,1)
   elseif CoDHUD_Presentation and not CoDHUD_Presentation:Acquire("killstreak") then
    break
   else
    earned=table.remove(earnedNotices,1)
    earned.started,earned.untilAt=now,now+3
    announceEarned(earned)
   end
  end
  if earned then
   local age=now-earned.started
   local alpha=255*math.Clamp(math.min(age/.12,(earned.untilAt-now)/.38),0,1)
   local settle=1-math.Clamp(age/.16,0,1)
   local iconSize=(108+18*settle)*scale
   local name=GW4X.UpperText(GW4X.Text(earned.definition.name))
   local title=earned.kills>0 and string.format(GW4X.Text("%d Kill Streak!"),earned.kills) or name
   local cx=w*.5
   surface.SetMaterial(GW4X.Callsign.KillstreakIcon(earned.definition.id))
   surface.SetDrawColor(255,255,255,alpha)
   surface.DrawTexturedRect(cx-iconSize*.5,166*scale-iconSize*.5,iconSize,iconSize)
   GW4X.Callsign.DrawGlowingText(title,54*scale,cx,264*scale,alpha,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,true)
   local binding=K.Binding:GetInt()
   local key=binding>0 and input.GetKeyName(binding)
   if key then
    local prompt=string.format(GW4X.Text("Press %s for %s."),string.upper(key),name)
    draw.SimpleTextOutlined(prompt,GW4X.Callsign.Font(34*scale),cx,319*scale,
     Color(247,248,242,alpha),TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,Color(19,23,20,alpha*.7))
   end
  end
 end
 local lookedAt=ply:GetEyeTrace().Entity
 if not placingSentry(ply) and K.CanPickUpSentry(ply,lookedAt) and not K.Effect(ply,"emp") then
  local before,after=GW4X.Text("Press and hold %s to pick up the turret."):match("^(.-)%%s(.*)$")
  GW4X.LoadoutActions.DrawPrompt({{before or "Press and hold ",color_white},
   {string.upper(GW4X.LoadoutActions.UseKeyLabel()),Color(255,220,0)},
   {after or " to pick up the turret.",color_white}},w*.5,h*.7,GW4X.Callsign.Font(27*scale))
 end
 if not placingSentry(ply) and K.DrawCrateObjectives then K.DrawCrateObjectives(ply,w,h,scale) end
 local claimed=K.ClaimedCrate(ply)
 local crate=claimed or lookedAt
 if not placingSentry(ply) and IsValid(crate) and crate:GetClass()=="gw4x_streak_crate"
  and (claimed or not IsValid(crate:GetNW2Entity("GW4X_Claimant"))
   and ply:GetPos():DistToSqr(crate:GetPos())<=120^2) then
  local id=crate:GetNW2String("GW4X_CrateReward","")
  local reward=K.ByID[id]
  if reward or id=="ammo" then
   local template=GW4X.Text("gw4x.crate.pickup."..id)
   local before,after=template:match("^(.-){key}(.*)$")
   local name=GW4X.Text(reward and reward.name or "ammo resupply")
   GW4X.LoadoutActions.DrawPrompt({{before or "Press and hold ",color_white},
    {string.upper(GW4X.LoadoutActions.UseKeyLabel()),Color(255,220,0)},
    {after or (" for "..name),color_white}},w*.5,h*.74,GW4X.Callsign.Font(31*scale))
  end
  if claimed then
   local start=crate:GetNW2Float("GW4X_ClaimStarted",now)
   local ends=crate:GetNW2Float("GW4X_ClaimEnds",now)
   local progress=math.Clamp((now-start)/math.max(ends-start,.01),0,1)
   local barW,barH=270*scale,15*scale
   local x,y=(w-barW)*.5,h*.4185
   draw.SimpleTextOutlined(GW4X.UpperText(GW4X.Text("gw4x.crate.capturing")),
    GW4X.Callsign.Font(25*scale,true),w*.5,y-11*scale,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_BOTTOM,1,color_black)
   surface.SetDrawColor(20,22,22,157)
   surface.DrawRect(x,y,barW,barH)
   surface.SetDrawColor(255,255,255,255)
   surface.DrawRect(x,y,barW*progress,barH)
  end
 end
 local nuke=GetGlobalFloat("GW4X_NukeAt",0)-now
 if nuke>0 then
  local x,y=CoDHUD_SX(264),CoDHUD_SY(29)
  local uiScale=CoDHUD_GetUIScale()
  drawDpadIcon("tactical_nuke",x,y,80*uiScale)
  local tenths=math.ceil(nuke*10)
  local countdown=string.format("%d:%02d.%d",math.floor(tenths/600),math.floor(tenths/10)%60,tenths%10)
  draw.SimpleTextOutlined(countdown,GW4X.Callsign.Font(31*uiScale,true),x,y+38*uiScale,
   Color(255,249,213),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER,2,Color(73,38,13))
 end
end)

net.Receive("GW4X_StreakCallScore",function()
 local score=net.ReadUInt(9)
 if CoDHUD_AddScore then CoDHUD_AddScore(score,true) end
end)

-- Outside the map Source draws no sky behind the world, so a streak view there first renders the map's
-- 3D skybox (from the sky camera, as Source does) or, without one, its 2D sky; the world then draws over it.
-- The streak aircraft and rounds are hidden for that pass, or they would show a second time in it.
local drawingSky
local outsideClasses={"gw4x_streak_missile","gw4x_streak_aircraft"}
hook.Add("PreDrawSkyBox","GW4X.Killstreak.OutsideSky",function() if drawingSky then return true end end)
hook.Add("RenderScene","GW4X.Killstreak.OutsideSky",function(origin,angles,fov)
 if drawingSky or not IsValid(LocalPlayer():GetNW2Entity("GW4X_StreakView")) then return end
 if bit.band(util.PointContents(origin),CONTENTS_SOLID)==0 then return end
 local scale=GetGlobal2Int("GW4X_SkyScale",0)
 local sky=scale>0 and GetGlobal2Vector("GW4X_SkyCamera")+origin/scale or GetGlobal2Vector("GW4X_SkyAnchor")
 local hidden={}
 for _,class in ipairs(outsideClasses) do
  for _,ent in ipairs(ents.FindByClass(class)) do if not ent:GetNoDraw() then ent:SetNoDraw(true);hidden[#hidden+1]=ent end end
 end
 drawingSky=true
 -- Without a sky camera, a far plane of 16 keeps only the 2D sky from the in-map anchor.
 render.RenderView({origin=sky,angles=angles,fov=fov,x=0,y=0,w=ScrW(),h=ScrH(),zfar=scale>0 and 30000 or 16,
  drawviewmodel=false,drawhud=false,dopostprocess=false,drawmonitors=false})
 drawingSky=nil
 for _,ent in ipairs(hidden) do if IsValid(ent) then ent:SetNoDraw(false) end end
 render.ClearDepth()
end)

-- Outside the map an aircraft or round sits in no leaf the ground can see, so Source never draws it.
-- Stretch its render bounds to the map's centre while it is out there; the model and its tracer then draw in the sky.
hook.Add("Think","GW4X.Killstreak.OutsideBounds",function()
 local anchor=GetGlobal2Vector("GW4X_SkyAnchor")
 for _,class in ipairs(outsideClasses) do
  for _,ent in ipairs(ents.FindByClass(class)) do
   local pos=ent:GetPos()
   if bit.band(util.PointContents(pos),CONTENTS_SOLID)~=0 then
    local pad=math.max(180,(ent:GetModelRadius() or 0)*ent:GetModelScale())
    ent:SetRenderBoundsWS(Vector(math.min(pos.x,anchor.x)-pad,math.min(pos.y,anchor.y)-pad,math.min(pos.z,anchor.z)-pad),
     Vector(math.max(pos.x,anchor.x)+pad,math.max(pos.y,anchor.y)+pad,math.max(pos.z,anchor.z)+pad))
    ent.GW4XOutsideBounds=true
   elseif ent.GW4XOutsideBounds then
    -- Back inside: the model's own bounds again (a tracer round re-sets its own on the next draw).
    ent.GW4XOutsideBounds,ent.TracerBounds=nil,nil
    ent:SetRenderBounds(ent:GetModelRenderBounds())
   end
  end
 end
end)

