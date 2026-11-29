local K=GW4X.Killstreaks
local art=K.SupportMaterialPath
local soundPath=K.SupportSoundPath
local function material(name) return Material(art..name..".png","smooth noclamp") end

local sweep,contactDot=material("compass_radarline"),Material("mw2/minimap/compassping_enemyfiring.png","smooth")
local contacts,sampledAt={},0
local sweeps={{revealed={}},{revealed={}}}
net.Receive("GW4X_UAVContacts",function()
 local snapshot={}
 for i=1,net.ReadUInt(8) do snapshot[net.ReadUInt(13)]=Vector(net.ReadInt(17),net.ReadInt(17),net.ReadInt(17)) end
 contacts,sampledAt=snapshot,CurTime()
end)

local radarCorners={{0,0},{1,0},{1,1},{0,1}}
local function sweepCoordinates(position,view)
 local bounds=view.bounds
 return .5-(position.y-bounds.centerY)/bounds.span,.5-(position.x-bounds.centerX)/bounds.span
end
local function clipSweep(poly,edge,direction)
 local clipped={}
 local previous=poly[#poly]
 for _,point in ipairs(poly) do
  local inside=(point.t-edge)*direction>=0
  if inside~=((previous.t-edge)*direction>=0) then
   local fraction=(edge-previous.t)/(point.t-previous.t)
   clipped[#clipped+1]={u=Lerp(fraction,previous.u,point.u),v=Lerp(fraction,previous.v,point.v),t=edge,
    along=Lerp(fraction,previous.along,point.along)}
  end
  if inside then clipped[#clipped+1]=point end
  previous=point
 end
 return clipped
end

local function drawSweepBand(x,y,w,h,lead,width,corners)
 local start=lead-width
 local textureStart,textureEnd=9/64,30/64
 local poly=clipSweep(clipSweep(corners,start,1),lead,-1)
 if #poly<3 then return end
 local vertices={}
 for i,p in ipairs(poly) do
  vertices[i]={x=x+p.u*w,y=y+p.v*h,u=Lerp((p.t-start)/width,textureStart,textureEnd),v=math.Clamp(p.along,0,1)}
 end
 surface.SetDrawColor(255,255,255,205)
 surface.DrawPoly(vertices)
end

function K.DrawUAVSweep(x,y,w,h,view,ply,dotSize,visualContacts,targetingMap)
 local state=sweeps[targetingMap and 2 or 1]
 visualContacts=visualContacts or {}
 if not K.Effect(ply,"uav") then
  if state.started then state.revealed,state.previous,state.started={},nil,nil end
  return
 end
 local now=CurTime()
 local map=GW4X.TacticalMap
 local activation=ply:GetNW2Float("GW4X_Streak_uav",now)-K.ByID.uav.duration
 if activation~=state.started then
  state.revealed,state.previous,state.started={},nil,activation
 end
 local revealed=state.revealed
 local progress=math.max(0,(now-state.started)/3.2)
 local phase=progress%1
 local last=state.previous or progress
 state.previous=progress
 -- Project the camera corners into the same north-up space as the sweep and its contacts.
 local corners={}
 for i,corner in ipairs(radarCorners) do
  local u,v=corner[1],corner[2]
  local across,along=v,u
  if not targetingMap then across,along=sweepCoordinates(map.UVToWorld(u,v,view),view) end
  corners[i]={u=u,v=v,t=across,along=along}
 end
 surface.SetMaterial(sweep)
 drawSweepBand(x,y,w,h,phase,.26,corners)
 if progress>=1 then drawSweepBand(x,y,w,h,phase+1,.26,corners) end

 if now-sampledAt<1 then
  for id,position in pairs(contacts) do
   local _,v,inside=map.WorldToUV(position,view)
   local crossing=(targetingMap and v or sweepCoordinates(position,view))+.04
   local crossed=math.floor(progress-crossing)>math.floor(last-crossing)
   if inside and crossed then revealed[id]={position=position,expires=now+2.3} end
  end
 end
 surface.SetMaterial(contactDot)
 for id,contact in pairs(revealed) do
  local leftToShow=contact.expires-now
  if leftToShow<=-.32 then revealed[id]=nil
  elseif not visualContacts[id] then
   local u,v,inside=map.WorldToUV(contact.position,view)
   if inside then
    surface.SetDrawColor(255,255,255,255*math.Clamp(1+leftToShow/.32,0,1))
    surface.DrawTexturedRect(x+u*w-dotSize/2,y+v*h-dotSize/2,dotSize,dotSize)
   end
  end
 end
end

local mapIcons={
 care_package={"compass_objpoint_littlebird_friendly","compass_objpoint_littlebird_busy",rotate=true},
 crate={"objective_air_crates_green","objective_air_crates_red"},
 predator_missile={"remotemissile_target_friendly","remotemissile_target_hostile",rotate=true},
 sentry_gun={"compassping_sentry_friendly","compassping_sentry_enemy",rotate=true},
 precision_airstrike={"compass_objpoint_airstrike_friendly","compass_objpoint_airstrike_busy",rotate=true},
 harrier_strike={"compass_objpoint_harrier_green","compass_objpoint_harrier_red",rotate=true},
 attack_helicopter={"compass_objpoint_helicopter_friendly","compass_objpoint_helicopter_busy",rotate=true},
 pave_low={"compass_objpoint_pavelow_green","compass_objpoint_pavelow_red",rotate=true},
 stealth_bomber={"compass_objpoint_b2_airstrike_friendly","compass_objpoint_b2_airstrike_enemy",rotate=true},
 chopper_gunner={"compass_objpoint_cobra_green","compass_objpoint_cobra_red",rotate=true},
 emergency_airdrop={"compass_objpoint_ac130_green","compass_objpoint_ac130_red",rotate=true},
 ac130={"compass_objpoint_ac130_green","compass_objpoint_ac130_red",rotate=true}
}
for _,row in pairs(mapIcons) do row[1],row[2]=material(row[1]),material(row[2]) end
local mapEntities,nextMapScan={},0
function K.MapEntities()
 if RealTime()>=nextMapScan then
  mapEntities=ents.FindByClass("gw4x_streak_*")
  nextMapScan=RealTime()+.25
 end
 return mapEntities
end
local iconCorners={{-1,-1,0,0},{1,-1,1,0},{1,1,1,1},{-1,1,0,1}}
local function drawMapIcon(brush,x,y,size,dx,dy)
 surface.SetMaterial(brush)
 if brush:Width()~=512 or brush:Height()~=128 then
  local width,height=brush:Width(),brush:Height()
  local fit=size/math.max(1,width,height)
  surface.DrawTexturedRectRotated(x,y,width*fit,height*fit,math.deg(math.atan2(-dx,-dy)))
  return
 end
 local frame=math.floor(CurTime()*12)%16
 local u,v=frame%8/8,math.floor(frame/8)/2
 local vertices,half={},size*.5
 for i,corner in ipairs(iconCorners) do
  local localX,localY=corner[1]*half,corner[2]*half
  vertices[i]={x=x-dy*localX-dx*localY,y=y+dx*localX-dy*localY,
   u=u+(corner[3]==0 and .5/512 or 1/8-.5/512),
   v=v+(corner[4]==0 and .5/128 or 1/2-.5/128)}
 end
 surface.DrawPoly(vertices)
end

function K.DrawMapMarkers(x,y,w,h,view,ply,iconScale,overhang)
 if not K.Enabled() or not IsValid(ply) then return end
 local map=GW4X.TacticalMap
 local size=math.Clamp(math.min(w,h)*.154,25,54)*(iconScale or 1)
 local inset=size*(overhang and .05 or .55)
 for _,ent in ipairs(K.MapEntities()) do
  if not IsValid(ent) or ent:GetNW2Bool("GW4X_SentryWreck",false) then continue end
  local class=ent:GetClass()
  local id=ent:GetNW2String("GW4X_Reward","")
  if class=="gw4x_streak_aircraft" and not ent:GetNW2Bool("GW4X_Airborne",false) then continue end
  if class=="gw4x_streak_missile" and id~="predator_missile" then continue end
  if class=="gw4x_streak_aircraft" and id=="sentry_gun" then id="care_package" end
  local row=mapIcons[class=="gw4x_streak_crate" and "crate" or id]
  local owner=K.OwnerOf(ent)
  if not row or not IsValid(owner) then continue end
  local friendly=owner==ply or CoDHUD.Factions.Relation(ply,owner)=="friendly"
  if not friendly and (id=="stealth_bomber" or class=="gw4x_streak_crate") then continue end
  local icon=row[friendly and 1 or 2]
  if icon:IsError() then continue end
  local u,v,inside=map.WorldToUV(ent:GetPos(),view,true)
  if not u then continue end
  local sx=math.Clamp(x+u*w,x+inset,x+w-inset)
  local sy=math.Clamp(y+v*h,y+inset,y+h-inset)
  if row.tint then
   surface.SetDrawColor(friendly and 125 or 255,friendly and 255 or 110,135,inside and 255 or 215)
  else
   surface.SetDrawColor(255,255,255,inside and 244 or 205)
  end
  local dx,dy=0,-1
  if row.rotate then dx,dy=map.MarkerDirection(ent:GetAngles().y,view) end
  drawMapIcon(icon,sx,sy,size,dx,dy)
 end
end

local targetArea=material("artilleryarea")
local targetArrow=material("artilleryarea_arrow")
local targetPanel
-- MW2 blurs the world behind the map but leaves the HUD sharp, so blur before the HUD draws.
local targetBlur=Material("pp/blurscreen")
hook.Add("RenderScreenspaceEffects","GW4X.AirSupport.TargetBlur",function()
 if not IsValid(targetPanel) then return end
 cam.Start2D()
 surface.SetMaterial(targetBlur);surface.SetDrawColor(255,255,255)
 for i=1,3 do
  targetBlur:SetFloat("$blur",i*2);targetBlur:Recompute()
  render.UpdateScreenEffectTexture();surface.DrawTexturedRect(0,0,ScrW(),ScrH())
 end
 cam.End2D()
end)
local function cancelTarget(serial)
 net.Start("GW4X_AirSupportConfirm");net.WriteUInt(serial,16);net.SendToServer()
end

function K.IsAirSupportTargetOpen()
 return IsValid(targetPanel)
end
function K.CloseAirSupportTarget(cancel)
 if not IsValid(targetPanel) then return false end
 if cancel~=false then cancelTarget(targetPanel.serial) end
 targetPanel:Remove()
 targetPanel=nil
 return true
end

net.Receive("GW4X_AirSupportTarget",function()
 local serial=net.ReadUInt(16)
 local reward=K.Definitions[net.ReadUInt(4)]
 local map=GW4X.TacticalMap
 if not reward or not K.UsesTargetMap(reward) or not map or not IsValid(LocalPlayer()) then
  cancelTarget(serial)
  return
 end
 K.CloseAirSupportTarget(false)
 local panel=vgui.Create("DPanel")
 targetPanel=panel
 panel.serial=serial
 panel:SetSize(ScrW(),ScrH())
 panel:MakePopup()
 panel:SetCursor("crosshair")
 panel.expires=CurTime()+60
 panel.opened=SysTime()
 panel.directional=reward.kind=="strike" or reward.kind=="bomber"
 panel.heading=LocalPlayer():EyeAngles().y%360

 function panel:CursorPoint()
  if not self.view then return end
  local mx,my=self:LocalCursorPos()
  local u,v=(mx-self.mapX)/self.mapSize,(my-self.mapY)/self.mapSize
  if u>=0 and u<=1 and v>=0 and v<=1 then return map.UVToWorld(u,v,self.view) end
 end

 function panel:UpdateHeading()
  local point=self:CursorPoint()
  if not point or not self.target then return end
  local delta=point-self.target
  if delta:LengthSqr()>24^2 then self.heading=delta:Angle().y%360 end
 end

 local function drawTargetPrompt(template,key,x,y,promptFont)
  local message=GW4X.Text(template)
  local before,after=message:match("^(.-)%%s(.*)$")
  if not before then before,after=message.." ","" end
  local text,accent=Color(253,255,247),Color(255,222,74)
  GW4X.LoadoutActions.DrawPrompt({{before,text},{"["..GW4X.Text(key).."]",accent},{after,text}},x,y,promptFont)
 end

 function panel:Paint(w,h)
  local scale=h/1080
  local size=math.floor(math.min(h,w*.88))
  local x,y=math.floor((w-size)*.5),math.floor((h-size)*.5)
  self.mapX,self.mapY,self.mapSize=x,y,size
  local ready,view=map.Draw(x,y,size,size,{full=true,alpha=255,ignoreJamming=true,supportTarget=true})
  self.view=ready and view or nil
  if self.aiming then self:UpdateHeading() end
  local point=self.target or self:CursorPoint()
  if point and self.view then
   local u,v=map.WorldToUV(point,self.view)
   local px,py=x+u*size,y+v*size
   -- MW2 reference (1080p map): the visible ring is 12.2% of the map wide; the circle art fills 66% of its texture.
   local markerSize=size*.186
   local dx,dy=map.MarkerDirection(self.heading,self.view)
   surface.SetMaterial(targetArea);surface.SetDrawColor(255,255,255,224)
   surface.DrawTexturedRect(px-markerSize*.5,py-markerSize*.5,markerSize,markerSize)
   if self.directional then
    surface.SetDrawColor(255,255,255,235)
    -- The flight line starts at the ring's far edge and the arrowhead sits just outside the near edge.
    drawMapIcon(targetArrow,px,py,size*.192,dx,dy)
   end
  end
  draw.SimpleTextOutlined(GW4X.Text(reward.name),GW4X.Callsign.Font(45*scale,"clean"),
   w*.5,y+30*scale,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,Color(35,57,53))
  local promptFont=GW4X.Callsign.Font(37*scale)
  local bottom=y+size-30*scale
  if self.waiting or self.notice then
   local message=self.waiting and "Calling in air support" or self.notice
   draw.SimpleText(GW4X.Text(message),promptFont,w*.5,bottom,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
  else
   if self.directional then drawTargetPrompt("Hold %s to aim","Right Mouse",w*.5,bottom-44*scale,promptFont) end
   drawTargetPrompt("Press %s to confirm target","Left Mouse",w*.5,bottom,promptFont)
  end
 end

 function panel:OnMousePressed(button)
  if self.waiting or not self.view then return end
  if self.directional and button==MOUSE_RIGHT then
   local point=self:CursorPoint()
   if not point then return end
   self.target,self.aiming,self.notice=point,true,nil
   self:MouseCapture(true)
   return
  end
  if button~=MOUSE_LEFT then return end
  local point=self.target or self:CursorPoint()
  if not point then return end
  self.waiting=true
  net.Start("GW4X_AirSupportConfirm")
  net.WriteUInt(self.serial,16)
  net.WriteFloat(point.x)
  net.WriteFloat(point.y)
  if self.directional then net.WriteFloat(self.heading%360) end
  net.SendToServer()
 end

 function panel:OnMouseReleased(button)
  if button~=MOUSE_RIGHT or not self.aiming then return end
  self:UpdateHeading()
  self.aiming,self.target=false,nil
  self:MouseCapture(false)
 end

 function panel:OnKeyCodePressed(key)
  if key==KEY_ESCAPE then K.CloseAirSupportTarget() end
 end

 function panel:Think()
  if self:GetWide()~=ScrW() or self:GetTall()~=ScrH() then self:SetSize(ScrW(),ScrH()) end
  local ply=LocalPlayer()
  local queue=IsValid(ply) and ply:GetNW2String("GW4X_StreakQueue","") or ""
  if CurTime()>self.expires or not IsValid(ply) or not ply:Alive() or queue:match("^[^,]+")~=reward.id
   or not K.Enabled() or GW4X.Rules.CountdownLocked() or gui.IsGameUIVisible() then K.CloseAirSupportTarget() end
 end
end)

net.Receive("GW4X_AirSupportResult",function()
 local serial,result=net.ReadUInt(16),net.ReadUInt(2)
 if not IsValid(targetPanel) or targetPanel.serial~=serial then return end
 if result~=1 then K.CloseAirSupportTarget(false) return end
 targetPanel.waiting=false
 targetPanel.notice="Select an area with clear airspace"
end)

hook.Remove("CreateMove","GW4X.Harrier.TargetInput")
hook.Add("CreateMove","GW4X.AirSupport.TargetInput",function(cmd)
 if not IsValid(targetPanel) then return end
 cmd:ClearButtons();cmd:ClearMovement();cmd:SetImpulse(0)
end)

local overlays={}
for i,gun in ipairs(K.AC130Guns) do overlays[i]=Material(art..gun.overlay,"smooth noclamp") end
local grain=material("ac130_overlay_grain")
local viperOverlay=material("viper_overlay_mp")
local viperHeading=material("viper_heading_mp")
local iffSelf=material("friendorfoe_self")
local iffHostile=material("friendorfoe_hostile")
local iffVehicle=material("friendorfoe_hostile_vehicle")
local troopFlare=material("thermal_flare")
local function drawOpticIcon(icon,x,y,size)
 if icon:IsError() then return end
 local width,height=icon:Width(),icon:Height()
 local fit=size/math.max(1,width,height)
 width,height=width*fit,height*fit
 surface.SetMaterial(icon)
 surface.DrawTexturedRect(x-width*.5,y-height*.5,width,height)
end
local viperLocked=material("viper_locked_box")
local viperLocking=material("viper_locking_box")

local arcMaterial=Material(art.."lightning")
local arcColor=Color(116,175,255)
effects.Register({
 Init=function(self,data)
  self.Origin=data:GetOrigin()
  self.Expires=CurTime()+1.35
  self.Directions={}
  local bounds=Vector(140,140,140)
  self:SetRenderBoundsWS(self.Origin-bounds,self.Origin+bounds)
 end,
 Think=function(self)
  -- Heavy crackle: six thick arcs that re-strike every few frames for most of a second.
  if CurTime()>=(self.Restrike or 0) then
   self.Restrike=CurTime()+.09
   for i=1,6 do self.Directions[i]=VectorRand():GetNormalized()*math.Rand(60,125) end
  end
  return CurTime()<self.Expires
 end,
 Render=function(self)
  if arcMaterial:IsError() then return end
  arcColor.a=math.Clamp((self.Expires-CurTime())/.68,0,1)*255
  render.SetMaterial(arcMaterial)
  for _,offset in ipairs(self.Directions) do
   render.DrawBeam(self.Origin,self.Origin+offset,34,0,1,arcColor)
  end
 end
},"gw4x_emp_arc")

local blastSmoke=art.."whitesmoke"
local fireball=Material(art.."fire_ball_atlas")
local flashAtlas=Material(art.."explosion_flash_atlas")
local flashSpark=Material(art.."exp_spark")
local blastExtent=Vector(210,210,210)
local function atlasBillboard(material,grid,index,center,size)
 if material:IsError() then return end
 local step=1/grid
 local u,v=(index%grid)*step,math.floor(index/grid)*step
 local margin=.5/material:Width()
 local view=EyeAngles()
 local right,up=view:Right()*size,view:Up()*size
 render.SetMaterial(material)
 mesh.Begin(MATERIAL_QUADS,1)
  mesh.Position(center-right+up);mesh.TexCoord(0,u+margin,v+margin);mesh.AdvanceVertex()
  mesh.Position(center+right+up);mesh.TexCoord(0,u+step-margin,v+margin);mesh.AdvanceVertex()
  mesh.Position(center+right-up);mesh.TexCoord(0,u+step-margin,v+step-margin);mesh.AdvanceVertex()
  mesh.Position(center-right-up);mesh.TexCoord(0,u+margin,v+step-margin);mesh.AdvanceVertex()
 mesh.End()
end
effects.Register({
 Init=function(self,data)
  local position,normal=data:GetOrigin(),data:GetNormal()
  local scale=math.Clamp(data:GetScale(),.3,2.5)
  local heavy=data:GetFlags()==1
  self.Started,self.Duration=CurTime(),heavy and .82 or .56
  self.Center=position
  self.Scale=scale
  self:SetRenderBoundsWS(position-blastExtent*scale,position+blastExtent*scale)
  local emitter=ParticleEmitter(position)
  if not emitter then return end
  for index=1,math.ceil((heavy and 9 or 6)*scale) do
   local particle=emitter:Add(blastSmoke,position+VectorRand()*8*scale)
   if particle then
    particle:SetVelocity((VectorRand()*85+normal*58+Vector(0,0,35))*scale)
    particle:SetDieTime(math.Rand(.8,1.1)+.42*scale)
    particle:SetStartAlpha(185);particle:SetEndAlpha(0)
    particle:SetStartSize(21*scale);particle:SetEndSize(91*scale)
    particle:SetColor(158,149,134)
    particle:SetAirResistance(42)
    particle:SetRoll(math.Rand(0,360))
   end
  end
  emitter:Finish()
 end,
 Think=function(self) return CurTime()-self.Started<self.Duration end,
 Render=function(self)
  local age=math.Clamp((CurTime()-self.Started)/self.Duration,0,.999)
  atlasBillboard(fireball,8,math.floor(age*64),self.Center+Vector(0,0,(12+26*age)*self.Scale),(66+50*age)*self.Scale)
 end
},"gw4x_support_blast")

effects.Register({
 Init=function(self,data)
  self.Center,self.Started=data:GetOrigin(),CurTime()
  self.Scale=math.max(.4,data:GetScale())
  self:SetRenderBoundsWS(self.Center-blastExtent,self.Center+blastExtent)
 end,
 Think=function(self) return CurTime()-self.Started<.35 end,
 Render=function(self)
  -- Flash/stun burst: the flash atlas plays across the whole burst, with a sharp star that dies fast.
  local elapsed=CurTime()-self.Started
  local age=math.Clamp(elapsed/.35,0,.999)
  atlasBillboard(flashAtlas,2,math.floor(age*4),self.Center,(60+150*age)*self.Scale)
  local fade=math.Clamp(1-elapsed/.35,0,1)
  render.SetMaterial(flashSpark)
  render.DrawSprite(self.Center,160*self.Scale*fade,160*self.Scale*fade,Color(255*fade^2,255*fade^2,255*fade^2,255*fade^2))
 end
},"gw4x_equipment_flash")

effects.Register({
 Init=function(self,data)
  local position=data:GetOrigin()
  local emitter=ParticleEmitter(position)
  if not emitter then return end
  local scale=math.Clamp(data:GetScale(),.5,2)
  for i=1,9 do
   local particle=emitter:Add(art.."smokpuff_atlased_"..math.random(0,15),position+VectorRand()*12*scale)
   if particle then
    particle:SetVelocity((VectorRand()*86+Vector(0,0,74))*scale)
    particle:SetAirResistance(70)
    particle:SetDieTime(math.Rand(.65,1.25))
    particle:SetStartAlpha(200);particle:SetEndAlpha(0)
    particle:SetStartSize(15*scale);particle:SetEndSize(76*scale)
    particle:SetRoll(math.Rand(0,360));particle:SetColor(155,141,124)
   end
  end
  emitter:Finish()
 end,
 Think=function() return false end
},"gw4x_equipment_explosion_smoke")

hook.Add("PostDrawTranslucentRenderables","GW4X.Support.HelicopterFire",function(depth,sky)
 if depth or sky then return end
 for _,aircraft in ipairs(K.MapEntities()) do
  if not IsValid(aircraft) or aircraft:GetClass()~="gw4x_streak_aircraft" then continue end
  local crashAt=aircraft:GetNW2Float("GW4X_HeliCrashAt",0)
  if crashAt>0 then
   local age=CurTime()-crashAt
   local tail=aircraft:LocalToWorld(Vector(aircraft:OBBMins().x*.85,0,aircraft:OBBMaxs().z*.35))
   atlasBillboard(fireball,8,math.floor(age*42)%36,tail,47+9*math.sin(age*16))
  end
 end
end)
local whiteHot=CreateMaterial("GW4X_AC130WhiteHot","UnlitGeneric",{["$basetexture"]="models/debug/debugwhite",["$model"]="1"})
local grade={
 ["$pp_colour_colour"]=0,["$pp_colour_contrast"]=1.22,["$pp_colour_brightness"]=-.055,
 ["$pp_colour_addr"]=0,["$pp_colour_addg"]=0,["$pp_colour_addb"]=0,
 ["$pp_colour_mulr"]=0,["$pp_colour_mulg"]=0,["$pp_colour_mulb"]=0
}
local targets,lastView,nextSightScan,aboveGround={},nil,0,0
local function visibleTargets(view,gunship)
 if view==lastView and CurTime()<nextSightScan then return targets end
 lastView,nextSightScan=view,CurTime()+.13
 targets={}
 local ply=LocalPlayer()
 local ac130=view:GetNW2String("GW4X_Reward","")=="ac130"
 local origin=gunship and K.GunshipEye(view) or view:GetPos()
 local facing=K.ControlAngles(ply,view):Forward()
 local candidates=ents.FindInCone(origin,facing,32000,.65)
 candidates[#candidates+1]=ply
 for _,ent in ipairs(candidates) do
  if not IsValid(ent) or ent==view or ent:Health()<=0 then continue end
  local marker
  if ent==ply then
   if targets.self then continue end
   marker="self"
  elseif ent:GetNW2Bool("GW4X_AirTarget",false) or ent:GetClass()=="gw4x_streak_sentry" then
   local owner=K.OwnerOf(ent)
   if IsValid(owner) and owner~=ply and CoDHUD.Factions.Relation(ply,owner)=="enemy" then marker="vehicle" end
  elseif K.IsEnemy(ply,ent) and not (GW4X.Loadouts and GW4X.Loadouts.HasPerk
   and GW4X.Loadouts.HasPerk(ent,"coldblooded")) then
   marker="hostile"
  elseif ent:IsPlayer() and CoDHUD.Factions.Relation(ply,ent)=="friendly" then
   marker="friendly"
  end
  if not marker then continue end
  local point=ent:WorldSpaceCenter()
  local trace=K.AirTrace({start=origin,endpos=point,mask=MASK_SHOT,filter={ply,view}})
  local visible=not trace.Hit or trace.Entity==ent
  if visible or ac130 and marker~="friendly" then
   targets[#targets+1]={entity=ent,marker=marker,visible=visible}
   if marker=="self" then targets.self=true end
  end
 end
 if gunship then
  local floor=K.AirTrace({start=origin,endpos=origin-Vector(0,0,32768),mask=MASK_SOLID_BRUSHONLY})
  aboveGround=floor.Hit and math.floor((origin.z-floor.HitPos.z)*.0254) or 0
 end
 return targets
end

local function capturingMap()
 return GW4X.TacticalMap and GW4X.TacticalMap.IsCapturing()
end

local pulseRing=Material(art.."distortion_ring")
local pulseWave=Material(art.."distortion_shc_wave")
local pulseUp=Vector(0,0,1)
local pulseColor=Color(175,223,255)
local pulses={}
local waveCenters={Vector(1,0,0),Vector(0,1,0),Vector(-1,0,0),Vector(0,-1,0)}
net.Receive("GW4X_EMPPulse",function()
 pulses[#pulses+1]={center=net.ReadVector(),radius=net.ReadFloat(),started=CurTime()}
end)
hook.Add("PostCleanupMap","GW4X.EMP.Pulse",function() pulses={} end)
hook.Add("PostDrawTranslucentRenderables","GW4X.EMP.Pulse",function(depth,_,sky3D)
 if depth or sky3D or capturingMap() or #pulses==0 then return end
 local now=CurTime()
 for i=#pulses,1,-1 do
  local pulse=pulses[i]
  local age=(now-pulse.started)/14
  if age>=1 then
   table.remove(pulses,i)
   continue
  end
  -- One slow, heavy sweep (14 s, easing out).
  do
   local progress=age
   local radius=Lerp(1-(1-progress)^2,16,pulse.radius)
   pulseColor.a=math.floor(255*math.min(1,(1-progress)*3))
   render.SetMaterial(pulseRing)
   render.DrawQuadEasy(pulse.center,pulseUp,radius*2.36,radius*2.36,pulseColor,0)
   render.SetMaterial(pulseWave)
   local width=radius*1.46
   for index,axis in ipairs(waveCenters) do
    render.DrawQuadEasy(pulse.center+axis*radius*.67+Vector(0,0,1),pulseUp,
     width,width*.5,pulseColor,(index-1)*90+90)
   end
  end
 end
end)

hook.Add("HUDPaintBackground","GW4X.AirSupport.TargetBackground",function()
 if IsValid(targetPanel) and not capturingMap() then
  Derma_DrawBackgroundBlur(targetPanel,targetPanel.opened)
 end
end)

hook.Add("RenderScreenspaceEffects","GW4X.AC130.Mono",function()
 if capturingMap() then return end
 local view,id=K.ActiveOptics()
 if not view then return end
 local crewed=K.IsCrewed(K.ByID[id])
 if id=="ac130" then
  local aim=K.ControlAngles(LocalPlayer(),view)
  local previous=view.GW4XOpticsBlurAngles or aim
  local travel=math.abs(math.AngleDifference(aim.y,previous.y))+math.abs(math.AngleDifference(aim.p,previous.p))
  local zoomAge=RealTime()-(view.GW4XZoomStarted or 0)
  view.GW4XOpticsBlurAngles=aim
  local blur=math.Clamp(travel*.11+math.max(0,1-zoomAge/.2)*.38,.14,.55)
  DrawMotionBlur(.35,blur,.012)
 elseif crewed then
  DrawMotionBlur(.42,.24,.012)
 end
 DrawColorModify(grade)
 if crewed and K.BlackHot then
  render.SetColorMaterial()
  render.OverrideBlend(true,BLEND_ONE_MINUS_DST_COLOR,BLEND_ZERO,BLENDFUNC_ADD,
   BLEND_ZERO,BLEND_ONE,BLENDFUNC_ADD)
  render.DrawScreenQuad()
  render.OverrideBlend(false)
 end
end)

hook.Add("PostDrawOpaqueRenderables","GW4X.AC130.WhiteHot",function(depth,_,sky3D)
 if depth or sky3D or capturingMap() then return end
 local view=K.ActiveCrewed()
 if not view then return end
 render.MaterialOverride(whiteHot)
 render.SuppressEngineLighting(true)
 for _,target in ipairs(visibleTargets(view,true)) do
  local ent=target.entity
  if target.visible and IsValid(ent) and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot()) then ent:DrawModel(STUDIO_RENDER) end
 end
 render.SuppressEngineLighting(false)
 render.MaterialOverride()
end)

local function bindName(action,native,fallback)
 local setting=GetConVar("gw4x_control_"..action)
 local configured=setting and setting:GetInt()
 local name=configured and configured>=0 and input.GetKeyName(configured) or input.LookupBinding(native,true)
 return string.upper(name or fallback)
end

local white=Color(245,247,242,225)
local yellow=Color(238,217,102)
local lastHUDView,lastChoice,selectedAt
local lockView,lockEntity,lockSince,lockX,lockY
local function drawViperLock(view,target,point,w,h,scale)
 local now=CurTime()
 if view~=lockView then lockView,lockEntity,lockX,lockY=view,nil,w*.5,h*.5 end
 if target~=lockEntity then lockEntity,lockSince=target,now end
 local span=math.min(w,h*16/9)
 local t=now*.75
 local roamX=w*.5+span*(math.sin(t)*.103+math.sin(t*1.87+.8)*.049)
 local roamY=h*.5+span*9/16*(math.sin(t*1.34+.9)*.137+math.sin(t*2.19)*.064)
 local acquired=target and now-lockSince>=.7
 local box=46*scale
 surface.SetDrawColor(255,255,255,225)
 if target then
  surface.SetMaterial(viperLocking)
  surface.DrawTexturedRect(point.x-box*.5,point.y-box*.5,box,box)
 end
 local x,y=roamX,roamY
 if acquired then x,y=point.x,point.y end
 local smoothing=1-math.exp(-FrameTime()*(acquired and 16 or 5))
 lockX,lockY=Lerp(smoothing,lockX,x),Lerp(smoothing,lockY,y)
 local tracker=box*.61
 surface.SetMaterial(viperLocked)
 surface.DrawTexturedRect(lockX-tracker*.5,lockY-tracker*.5,tracker,tracker)
end
local opticsShotView,opticsShotAt,opticsShotStrength
local weaponOrder={3,2,1}
local leftLabels={"RAY","FF 30","LIR","BORE"}
local rightLabels={"N","T","S","F","Q","Z","T","G","T"}

local function drawGunshipHUD(view,choice,w,h,scale,id)
 local helicopter=K.IsChopperGunner(K.ByID[id])
 local guns=K.AC130Guns
 if view~=lastHUDView or choice~=lastChoice then
  lastHUDView,lastChoice,selectedAt=view,choice,CurTime()
 end
 local big=GW4X.Callsign.Font(47*scale)
 local smaller=GW4X.Callsign.Font(34*scale)
 local aim=K.ControlAngles(LocalPlayer(),view)
 if helicopter then
  local u=(aim.y%360)/360
  surface.SetMaterial(viperHeading)
  surface.SetDrawColor(255,255,255,218)
  local headingWidth=math.min(w*.6,h*.65)
  local headingHeight=headingWidth*viperHeading:Height()/math.max(1,viperHeading:Width()*.6)
  surface.DrawTexturedRectUV((w-headingWidth)*.5,h*.1,headingWidth,headingHeight,u-.3,0,u+.3,1)
  draw.SimpleText(GW4X.Text("Chopper Gunner"),smaller,w-40*scale,h*.065,white,TEXT_ALIGN_RIGHT)
 else
  draw.SimpleText("0     A-G     MAN     NARO",big,0,h*.075,white)
 for index,label in ipairs(leftLabels) do
  draw.SimpleText(label,big,0,h*(index==4 and .39 or .075+.062*index),white)
 end
 for index,label in ipairs(rightLabels) do
  draw.SimpleText(label,big,w-5*scale,h*(.114+(index-1)*.069),white,TEXT_ALIGN_RIGHT)
 end
  draw.SimpleText(string.format("%03d",math.floor(aim.y%360)),big,w*.76,h*.086,white)
  draw.SimpleText(aboveGround.." AGL",big,w*.924,h*.13,white,TEXT_ALIGN_RIGHT)
 end
 if helicopter then
  draw.SimpleText(K.ChopperGun.name,smaller,w*.035,h*.91,white)
 else
  for line,index in ipairs(weaponOrder) do
   local selected=index==choice
   local pulse=.5+.5*math.cos((CurTime()-selectedAt)*10)
   local color=selected and Color(white.r,white.g,white.b,170+pulse*85) or white
   draw.SimpleText(GW4X.Text(guns[index].name),big,w*.035,h*(.82+(line-1)*.061),color)
  end
 end
 -- Flares out: the lower left flashes for 3 s.
 if not helicopter and CurTime()<(K.FlaresFlashUntil or 0) and CurTime()*4%2<1 then
  draw.SimpleText(GW4X.Text("FLARES"),big,w*.035,h*.755,white)
 end
 local reloading=not helicopter and view:GetNW2Float("GW4X_AC130Reload"..choice,0)>CurTime()
 if reloading then
  draw.SimpleText(GW4X.Text("Reloading"),big,w*.5,h*.747,white,TEXT_ALIGN_CENTER)
 end
 local use=bindName("use","+use","E")
 local actions=GW4X.LoadoutActions
 local thermalKey="gw4x.optics.thermal"
 local thermalLabel=GW4X.Text(thermalKey)
 if thermalLabel==thermalKey then thermalLabel=GW4X.Text("Toggle Thermal") end
 actions.DrawPrompt({{use,yellow},{"  "..thermalLabel,white}},w*.775,h*.74,smaller)
 if not helicopter then
  local change=string.upper(input.LookupBinding("slot1",true) or "1").." "..GW4X.Text("or").." "..string.upper(input.LookupBinding("slot2",true) or "2")
  actions.DrawPrompt({{change,yellow},{"  "..GW4X.Text("Change Weapon"),white}},w*.79,h*.788,smaller)
 end
 if not helicopter then
  draw.SimpleText(reloading and "L1514  RLD" or "L1514  RDY",big,w*.5,h*.95,white,TEXT_ALIGN_CENTER)
  local remaining=math.max(0,math.ceil(view:GetNW2Float("GW4X_SupportEnds",CurTime())-CurTime()))
  draw.SimpleText(string.format("%d:%02d",math.floor(remaining/60),remaining%60),big,w*.83,h*.95,white)
 end
 local since=LocalPlayer():GetNW2Float("GW4X_AC130ExitSince",0)
 if since>0 and CurTime()-since>.35 then
  local progress=math.Clamp((CurTime()-since)/3,0,1)
  local y=h*(helicopter and .913 or .844)
  surface.SetDrawColor(220,230,223,130);surface.DrawOutlinedRect(w*.775-90*scale,y,180*scale,6*scale)
  surface.SetDrawColor(235,241,233,255);surface.DrawRect(w*.775-90*scale,y,180*scale*progress,6*scale)
  local label=helicopter and "Exiting Chopper Gunner" or "Exiting AC130"
  draw.SimpleText(GW4X.Text(label),smaller,w*.775,y-6*scale,white,TEXT_ALIGN_CENTER,TEXT_ALIGN_BOTTOM)
 end
end

hook.Remove("HUDPaint","GW4X.AC130.Optics")
hook.Add("HUDPaintBackground","GW4X.Killstreak.Optics",function()
 local view,id=K.ActiveOptics()
 if not view then lastHUDView,lockView=nil,nil;return end
 local gunship=K.IsCrewed(K.ByID[id])
 local w,h=ScrW(),ScrH()
 local scale=h/1080
 local choice=id=="ac130" and math.max(1,view:GetCannonIndex()) or 1
 local helicopter=K.IsChopperGunner(K.ByID[id])
 local overlay=helicopter and viperOverlay or overlays[choice]
 if not overlay then return end
 local shotAge=view==opticsShotView and CurTime()-opticsShotAt or 1
 local burst=math.max(0,1-shotAge*8)*(opticsShotStrength or 0)
 surface.SetMaterial(grain);surface.SetDrawColor(255,255,255,(gunship and 28 or 19)+burst)
 local ratio=(w/h)/(grain:Width()/math.max(grain:Height(),1))
 local u,v=math.min(1,ratio),math.min(1,1/ratio)
 local flip=math.floor(RealTime()*24)%2==0
 surface.DrawTexturedRectUV(0,0,w,h,flip and (1+u)*.5 or (1-u)*.5,(1-v)*.5,
  flip and (1-u)*.5 or (1+u)*.5,(1+v)*.5)
 -- The locking box takes the enemy nearest the centre anywhere inside the Viper frame.
 local lockTarget,lockPoint,lockDistance=nil,nil,(math.min(w,h*16/9)*.3)^2
 for _,target in ipairs(visibleTargets(view,gunship)) do
  local ent=target.entity
  if not IsValid(ent) then continue end
  local p=ent:WorldSpaceCenter():ToScreen()
  if not p.visible or p.x<0 or p.x>w or p.y<0 or p.y>h then continue end
  if target.marker=="friendly" or target.marker=="self" then
   local pulse=(CurTime()*1.7+ent:EntIndex()*.13)%1
   if target.visible and pulse<.48 then
    surface.SetDrawColor(255,255,255,math.floor(252*(1-pulse/.55)))
    drawOpticIcon(troopFlare,p.x,p.y,35*scale)
   end
   if target.marker=="friendly" then continue end
  end
  local isVehicle=target.marker=="vehicle"
  surface.SetDrawColor(255,255,255,255)
  drawOpticIcon(target.marker=="self" and iffSelf or isVehicle and iffVehicle or iffHostile,
   p.x,p.y,(isVehicle and 56 or 34)*scale)
  if helicopter and target.marker=="hostile" and target.visible and ent:IsPlayer() then
   local distance=(p.x-w*.5)^2+(p.y-h*.5)^2
   if distance<lockDistance then lockTarget,lockPoint,lockDistance=ent,p,distance end
  end
 end
 if helicopter then drawViperLock(view,lockTarget,lockPoint,w,h,scale) end
 surface.SetMaterial(overlay)
  surface.SetDrawColor(255,255,255,255)
  local maxW=helicopter and w or math.min(w,h*1.32)
  local maxH=helicopter and h or maxW
  local artW,artH=math.max(1,overlay:Width()),math.max(1,overlay:Height())
  local fit=math.min(maxW/artW,maxH/artH)
  local drawW,drawH=artW*fit,artH*fit
  surface.DrawTexturedRect((w-drawW)*.5,(h-drawH)*.5,drawW,drawH)
 if gunship then drawGunshipHUD(view,choice,w,h,scale,id) end
end)

local lastGun,lastGunship,flareHeld
hook.Add("Think","GW4X.AC130.InputAudio",function()
 local view=K.ActiveGunship()
 if not view then lastGun,lastGunship,flareHeld=nil,nil,nil return end
 local gun=view:GetCannonIndex()
 if lastGunship==view and lastGun~=gun and K.SupportAudioEnabled() then
  surface.PlaySound(soundPath.."elm_ac130_hydraulics08.wav")
 end
 lastGun,lastGunship=gun,view
 local custom=GetConVar("gw4x_control_melee")
 local native=input.LookupBinding("quick_mw2knife",true)
 local useDefault=(not custom or custom:GetInt()<0) and not native
 local down=useDefault and input.IsKeyDown(KEY_V) and not IsValid(vgui.GetKeyboardFocus()) and not vgui.CursorVisible()
 if down and flareHeld==false then RunConsoleCommand("quick_mw2knife") end
 flareHeld=down
end)

local ambient

net.Receive("GW4X_AC130Fire",function()
 local index=net.ReadUInt(2)
 local reloading=net.ReadBool()
 local view,id=K.ActiveCrewed()
 if not view then return end
 local gun=K.AC130Guns[index]
 if index==0 and id=="chopper_gunner" then
  opticsShotView,opticsShotAt,opticsShotStrength=view,CurTime(),28
  K.GunnerShotAt=CurTime()
  if K.SupportAudioEnabled() then
   LocalPlayer():EmitSound(soundPath.."weap_20mm_chopgunner_player.wav",0,100,.93,CHAN_WEAPON)
  end
  return
 end
 if not gun or id~="ac130" then return end
 opticsShotView,opticsShotAt,opticsShotStrength=view,CurTime(),71/index
 if not K.SupportAudioEnabled() then return end
 surface.PlaySound(soundPath..gun.fire)
 if ambient and ambient.view==view then
  ambient.rollIn=false
  if index==1 then
   ambient.shotCallAt=CurTime()+.12
   if reloading then ambient.readyAt=CurTime()+gun.reloadTime end
  end
 end
 if reloading and gun.reload then
  timer.Simple(index==1 and .65 or .27,function()
   if K.ActiveGunship()==view and view:GetCannonIndex()==index
    and K.SupportAudioEnabled() then surface.PlaySound(soundPath..gun.reload) end
  end)
 end
end)

local crewRoles={"plt_01","nav_01","tvo_01","gnr_01"}
local crewFactions={arab="ab",ussr="ru",militia="pg"}

local function playOpticsClip(session,slot,clip,gain,loop)
 local old=session[slot]
 if old and IsValid(old.channel) then old.channel:Stop() end
 local request={loading=true}
 session[slot]=request
 sound.PlayFile("sound/"..soundPath..clip,"noplay",function(channel)
  request.loading=false
  if not IsValid(channel) then return end
  if ambient~=session or session[slot]~=request then channel:Stop();return end
  request.channel=channel
  channel:EnableLooping(loop)
  channel:SetVolume(gain)
  channel:Play()
 end)
end

local function stopAmbient()
 if not ambient then return end
 for _,slot in ipairs({"motor","ignition","rattle","radio"}) do
  local request=ambient[slot]
  if request and IsValid(request.channel) then request.channel:Stop() end
 end
 ambient=nil
end

hook.Add("Think","GW4X.Killstreak.OpticsAudio",function()
 local view,id=K.ActiveOptics()
 local ply=LocalPlayer()
 if not view and IsValid(ply) and not (GW4X.MenuScene and GW4X.MenuScene.IsActive()) then
  local missile=ply:GetNW2Entity("GW4X_StreakView")
  if IsValid(missile) and missile:GetNW2String("GW4X_Reward","")=="predator_missile" then
   view,id=missile,"predator_missile"
  end
 end
 local now=CurTime()
 local boost=view and id=="predator_missile" and view:GetNW2Float("GW4X_PredatorBoostAt",0) or 0
 local ignite=boost>0 and not view.GW4XPredatorIgnitionHandled
 if ignite then view.GW4XPredatorIgnitionHandled=true end
 if not view or not K.SupportAudioEnabled() then stopAmbient();return end
 local gunship=id=="ac130"
 local helicopter=id=="chopper_gunner"
 if not ambient or ambient.view~=view then
  stopAmbient()
  ambient={view=view,nextRattle=now+7,nextRadio=now+1.2,crewIndex=1,
   readyAt=gunship and now+4 or nil,rollIn=gunship}
  view.GW4XOpticsBlurAngles=nil
 end
 local session=ambient
 if ignite and now-boost<.45 then
  playOpticsClip(session,"ignition","predator_missile_boost.wav",.84,false)
 end
 local clip,gain
 if gunship then
  clip,gain="amb_ac130_int0v2_lr.mp3",.34
 elseif helicopter then
  clip,gain="veh_cobra_move_loop_v3res.wav",.19
 elseif boost>0 then
  clip,gain="weap_rpg_trail_loop_flamehiss2.wav",.62
 else
  clip,gain="weap_rpg_loop_trail2_stereo.wav",.43
 end
 if session.loopClip~=clip then
  session.loopClip=clip
  playOpticsClip(session,"motor",clip,gain,true)
 end
 if not gunship then return end
 if now>=session.nextRattle then
  session.nextRattle=now+math.Rand(8,13)
  local rattle=math.random(2)==1 and "elm_ac130_rattles01.wav" or "elm_ac130_rattles03.wav"
  playOpticsClip(session,"rattle",rattle,.24,false)
 end
 local radio=session.radio
 if radio and (radio.loading or IsValid(radio.channel) and radio.channel:GetState()==GMOD_CHANNEL_PLAYING) then return end
 local line,gain
 if session.shotCallAt and now>=session.shotCallAt then
  if now-session.shotCallAt<1.6 then line,gain="ac130_gnr_shot1_01.wav",.68 end
  session.shotCallAt=nil
 elseif session.rollIn and now>=session.nextRadio then
  session.rollIn=false
  line,gain="ac130_plt_rollinin_01.wav",.62
 elseif session.readyAt and now>=session.readyAt then
  session.readyAt=nil
  if view:GetCannonIndex()==1 and view:GetNW2Float("GW4X_AC130Reload1",0)<=now
   and now-(session.lastReady or -10)>=9 then
   session.lastReady=now
   line,gain="ac130_gnr_gunready1_01.wav",.62
  end
 elseif now>=session.nextRadio then
  local prefix=crewFactions[ply:GetNW2String("CoDHUD_Faction","")] or "af"
  line,gain=prefix.."_ac130_"..crewRoles[session.crewIndex].."_r.wav",.48
  session.crewIndex=session.crewIndex%#crewRoles+1
 end
 if line then
  session.nextRadio=now+SoundDuration(soundPath..line)+math.Rand(4.5,7)
  playOpticsClip(session,"radio",line,gain,false)
 end
end)
hook.Add("ShutDown","GW4X.Killstreak.OpticsAudio",stopAmbient)
hook.Add("PostCleanupMap","GW4X.Killstreak.OpticsAudio",stopAmbient)

for _,id in ipairs({"GW4X.Predator.Trail","GW4X.Aircraft.WingTrails"}) do
 hook.Remove("Think",id)
 hook.Remove("PostDrawTranslucentRenderables",id)
 hook.Remove("PostCleanupMap",id)
end
hook.Remove("NetworkEntityCreated","GW4X.Predator.Trail")

local trailMaterial=Material(art.."smoke_trail01")
local trailColor=Color(255,255,255)
local trailStyles={
 wing={life=1.25, width=7, spread=7, alpha=225, step=4, jump=2200},
 predator={life=2.15, width=8, spread=8, alpha=220, step=1, jump=420},
 frag={life=.22, width=3, spread=-2.5, alpha=220, step=.5, jump=110}
}
local wingTips={
 ["models/gw4x/killstreaks/f15.mdl"]={Vector(-178,252,12),Vector(-178,-252,12)},
 ["models/gw4x/killstreaks/mig29.mdl"]={Vector(-171,222,12),Vector(-171,-222,12)},
 ["models/gw4x/killstreaks/harrier.mdl"]={Vector(-100,181,15),Vector(-100,-181,15)}
}

local trailSources={
 gw4x_streak_missile=function(ent)
  local reward=ent:GetNW2String("GW4X_Reward","")
  if reward=="predator_missile" then return trailStyles.predator end
  if reward~="" then return false end
 end,
 gw4x_streak_aircraft=function(ent)
  local model=ent:GetModel()
  if wingTips[model] then return trailStyles.wing end
  if model and model~="" then return false end
 end,
 gw4x_equipment_projectile=function(ent)
  local kind=ent:GetEquipmentKind()
  if kind=="frag" then return trailStyles.frag end
  if kind~="" then return false end
 end
}
local sources,trails,lastTrailFrame={},{},nil

local function trackTrail(ent)
 local resolver=trailSources[ent:GetClass()]
 if resolver then sources[ent]={resolve=resolver} end
end
for class in pairs(trailSources) do
 for _,ent in ipairs(ents.FindByClass(class)) do trackTrail(ent) end
end
hook.Add("NetworkEntityCreated","GW4X.WhiteTrails",trackTrail)
hook.Add("PostCleanupMap","GW4X.WhiteTrails",function()
 sources,trails,lastTrailFrame={},{},nil
 mapEntities,nextMapScan={},0
 for class in pairs(trailSources) do
  for _,ent in ipairs(ents.FindByClass(class)) do trackTrail(ent) end
 end
end)

local function detachTrail(source)
 if source.trail then source.trail.head=nil;source.trail=nil end
end

local function updateTrails(now)
 for ent,source in pairs(sources) do
  if not IsValid(ent) then
   detachTrail(source)
   sources[ent]=nil
   continue
  end
  if ent:IsDormant() or ent:GetNoDraw() or ent:GetNW2Bool("GW4X_StopWingTrail",false) then
   detachTrail(source)
   continue
  end
  local style=source.style
  if not style then
   style=source.resolve(ent)
   if style==false then sources[ent]=nil end
   if not style then continue end
   source.style=style
  end

  local origin=ent:GetRenderOrigin() or ent:GetPos()
  local left,right=origin,nil
  if style==trailStyles.wing then
   local tip=wingTips[ent:GetModel()]
   if not tip then detachTrail(source);continue end
   local angles=ent:GetRenderAngles() or ent:GetAngles()
   local scale=ent:GetModelScale()
   left=LocalToWorld(tip[1]*scale,angle_zero,origin,angles)
   right=LocalToWorld(tip[2]*scale,angle_zero,origin,angles)
  elseif style==trailStyles.predator then
   left=origin-(ent:GetRenderAngles() or ent:GetAngles()):Forward()*20
  end

  local trail=source.trail
  local last=trail and trail[#trail]
  local distance=last and last[1]:DistToSqr(left) or 0
  if not last or distance>style.jump^2 then
   detachTrail(source)
   trail={style=style,head=nil}
   source.trail=trail
   trails[#trails+1]=trail
   last=nil
  end
  if not last or (now-last[3]>=1/60 and distance>=style.step^2) then
   trail[#trail+1]={left,right,now}
   trail.head=nil
  elseif distance>.01 then
   trail.head={left,right,now}
  else
   trail.head=nil
  end
 end
 for i=#trails,1,-1 do
  local trail=trails[i]
  while trail[1] and now-trail[1][3]>=trail.style.life do table.remove(trail,1) end
  if #trail==0 then table.remove(trails,i) end
 end
end

local function addTrailPoint(point,side,style,now)
 local fresh=math.Clamp(1-(now-point[3])/style.life,0,1)
 trailColor.a=style.alpha*fresh
 render.AddBeam(point[side],style.width+style.spread*(1-fresh),fresh,trailColor)
end

hook.Add("PostDrawTranslucentRenderables","GW4X.WhiteTrails",function(depth,_,sky3D)
 if depth or sky3D or capturingMap() then return end
 local now=CurTime()
 local frame=FrameNumber()
 if frame~=lastTrailFrame then
  lastTrailFrame=frame
  updateTrails(now)
 end
 if #trails==0 then return end
 render.SetMaterial(trailMaterial)
 for _,trail in ipairs(trails) do
  local head=trail.head
  local count=#trail+(head and 1 or 0)
  if count<2 then continue end
  local style=trail.style
  for side=1,style==trailStyles.wing and 2 or 1 do
   render.StartBeam(count)
   for _,point in ipairs(trail) do addTrailPoint(point,side,style,now) end
   if head then addTrailPoint(head,side,style,now) end
   render.EndBeam()
  end
 end
end)

-- AC-130 Angel of Death flares: two wings of burning flares fanned out to the sides, arcing down under
-- drag and gravity, each dragging a widening smoke trail. Sized to read from the ground.
local flareGlow,flareCore,flareTrail=Material("sprites/light_glow02_add"),Material("effects/yellowflare"),Material("trails/smoke")
local flareBursts={}
local FLARE_TRAIL_LIFE=3.5
-- The gunner's missile warning: the alarm for an incoming rocket, the flash once flares are out.
net.Receive("GW4X_AC130Warning",function()
 if net.ReadBool() then K.FlaresFlashUntil=CurTime()+3 return end
 local cv=GetConVar("codhud_quickdisable_audio")
 if not (cv and cv:GetBool()) then surface.PlaySound("gw4x/audio/alarm_missile_incoming_01.wav") end
end)
net.Receive("GW4X_AC130Flares",function()
 local origin,forward=net.ReadVector(),net.ReadNormal()
 local right=forward:Cross(vector_up):GetNormalized()
 local now=CurTime()
 local burst={origin=origin,flash=now}
 -- Each pair goes out wider and steeper down than the last, so the wings droop under the aircraft.
 for i=1,24 do
  local side,rank=i%2==0 and 1 or -1,math.ceil(i/2)/12
  burst[i]={pos=origin+right*side*40,born=now+math.floor((i-1)/2)*.03,burn=math.Rand(3.6,4.8),trail={},nextSample=0,
   vel=forward*(300-math.random()*300)+right*side*(350+rank*900)+Vector(0,0,-120-rank*820+math.Rand(-70,70))}
 end
 flareBursts[#flareBursts+1]=burst
 local cv=GetConVar("codhud_quickdisable_audio")
 if cv and cv:GetBool() then return end
 -- Played flat, at full volume for every player wherever they are. (BASS's 3D mode needs mono audio;
 -- this file is stereo, so a 3D channel never played.)
 sound.PlayFile("sound/"..K.SupportSoundPath.."veh_ac130_flares_burst.wav","noblock",function(channel)
  if IsValid(channel) then channel:Play() end
 end)
end)
hook.Add("Think","GW4X.AC130Flares.Move",function()
 if #flareBursts==0 then return end
 local now,dt=CurTime(),FrameTime()
 for b=#flareBursts,1,-1 do
  local burst,alive,lit=flareBursts[b],false,nil
  for _,flare in ipairs(burst) do
   local age=now-flare.born
   if age<0 then alive=true
   elseif age<flare.burn then
    flare.vel=flare.vel*math.exp(-.9*dt)
    flare.vel.z=flare.vel.z-380*dt
    flare.pos=flare.pos+flare.vel*dt
    if now>=flare.nextSample then flare.trail[#flare.trail+1]={flare.pos,now};flare.nextSample=now+.05 end
    lit=lit or flare.pos
   end
   if age<flare.burn+FLARE_TRAIL_LIFE then alive=true end
  end
  if lit then
   local light=DynamicLight(0x7A10+b)
   if light then
    light.pos,light.r,light.g,light.b=lit,255,196,130
    light.brightness,light.size,light.decay,light.dietime=4,3600,1500,now+.1
   end
  end
  if not alive then table.remove(flareBursts,b) end
 end
end)
hook.Add("PostDrawTranslucentRenderables","GW4X.AC130Flares.Draw",function(_,skybox)
 if skybox or #flareBursts==0 then return end
 local now=CurTime()
 for _,burst in ipairs(flareBursts) do
  -- The launch: a white flash at the aircraft over the first third of a second.
  local flash=1-(now-burst.flash)/.35
  if flash>0 then
   render.SetMaterial(flareGlow)
   render.DrawSprite(burst.origin,1600*flash,1600*flash,Color(255,240,210,220*flash))
  end
  for _,flare in ipairs(burst) do
   local burning=now>=flare.born and now-flare.born<flare.burn
   local trail=flare.trail
   if #trail>1 then
    render.SetMaterial(flareTrail)
    render.StartBeam(#trail+(burning and 1 or 0))
    for k,point in ipairs(trail) do
     local age=now-point[2]
     render.AddBeam(point[1],58+age*95,k/#trail,Color(235,235,230,175*math.Clamp(1-age/FLARE_TRAIL_LIFE,0,1)))
    end
    if burning then render.AddBeam(flare.pos,58,1,Color(255,255,255,175)) end
    render.EndBeam()
   end
   if burning then
    local flicker=.85+math.random()*.3
    render.SetMaterial(flareGlow)
    render.DrawSprite(flare.pos,600*flicker,600*flicker,Color(255,214,150))
    render.SetMaterial(flareCore)
    render.DrawSprite(flare.pos,200*flicker,200*flicker,Color(255,255,240))
   end
  end
 end
end)
-- Ground players hear the gunship map-wide; the client owns this drone so distance never culls it.
local drones,nextDroneScan={},0
local droneClip=K.SupportSoundPath.."veh_ac130_dist_loop.wav"
hook.Add("Think","GW4X.AC130.GroundDrone",function()
 local now=RealTime()
 if now<nextDroneScan then return end
 nextDroneScan=now+.1
 local crewed,seen=K.ActiveOptics(),{}
 if K.SupportAudioEnabled() then
  for _,ent in ipairs(ents.FindByClass("gw4x_streak_aircraft")) do
   if ent~=crewed and ent:GetNW2String("GW4X_Reward","")=="ac130" and ent:GetNW2Bool("GW4X_Airborne",false) then
    seen[ent]=true
    local drone=drones[ent]
    if not drone then
     drone={patch=CreateSound(ent,droneClip),restart=0}
     drone.patch:SetSoundLevel(0)
     drones[ent]=drone
    end
    local volume=.55*math.Clamp(1-EyePos():Distance(ent:GetPos())/24000,.3,1)
    if now>=drone.restart then
     drone.patch:Stop();drone.patch:PlayEx(volume,100)
     drone.restart=now+SoundDuration(droneClip)
    else drone.patch:ChangeVolume(volume,.1) end
   end
  end
 end
 for ent,drone in pairs(drones) do
  if not seen[ent] then drone.patch:Stop();drones[ent]=nil end
 end
end)
