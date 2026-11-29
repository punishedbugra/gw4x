GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- One reference layout for Choose Class and Create a Class.
GW4X.ClassPreview = GW4X.ClassPreview or {}
local P=GW4X.ClassPreview
local function T(value)return GW4X.Text and GW4X.Text(value)or value end
local materials={}
local crops=include("gw4x_loadout/cl_icon_crops.lua")

local function material(path)
 if not isstring(path) or path == "" then return end
 if not materials[path] then materials[path] = Material(path, "smooth") end
 return materials[path]
end

function P.AttachmentMaterial(id, class)
 local attachment = GW4X.Loadouts.GetAttachmentDefinition(class, id)
 if not attachment then return end
 local art = GW4X.Loadouts.GetAttachmentArt(id, attachment)
 if art then return material("gw4x_loadout/attachments/weapon_attachment_" .. art .. ".png") end
 local icon = attachment.Icon
 return isstring(icon) and material(icon:gsub("^materials/", "")) or icon
end

function P.DrawCamo(camo, x, y, w, h, alpha, reverse)
 local mat = camo and material(camo.material)
 if not mat or mat:IsError() then return end
 surface.SetMaterial(mat)
 surface.SetDrawColor(255, 255, 255, alpha)
 surface.DrawTexturedRectUV(x, y, w, h, reverse and 1 or 0, 0, reverse and 0 or 1, 1)
end

local function image(path,x,y,w,h,rightAlign)
 local mat=material(path)
 if not mat or mat:IsError() then return end
 local crop=crops[path]
 local ratio=crop and crop[5] or mat:Width()/math.max(1,mat:Height())
 local iw,ih=math.min(w,h*ratio),math.min(h,w/ratio)
 local left = x + (w-iw) * (rightAlign and 1 or .5)
 local top = y + (h-ih) * .5
 surface.SetMaterial(mat) surface.SetDrawColor(255,255,255)
 if crop then
  surface.DrawTexturedRectUV(left,top,iw,ih,crop[1],crop[2],crop[3],crop[4])
 else surface.DrawTexturedRect(left,top,iw,ih)end
end
P.DrawImage=image
function P.Create(parent,data,privateMatch)
 local panel=vgui.Create("DPanel",parent)
 panel:SetMouseInputEnabled(false)
 local weaponAttachments = {}
 for index, weapon in ipairs({data.primary or {}, data.secondary or {}}) do
  local icons = {}
  for _, id in ipairs(weapon.attachments or {}) do
   local mat = P.AttachmentMaterial(id, weapon.class)
   if type(mat) == "IMaterial" and not mat:IsError() then icons[#icons + 1] = mat end
  end
  weaponAttachments[index] = icons
 end
 local scale=ScrH()/1080
 GW4X.CreateFont("GW4XClassPreviewTitle",{font="BankGothic Md BT",size=math.Round(32*scale),weight=500,antialias=true})
 GW4X.CreateFont("GW4XClassPreviewText",{font="Conduit ITC",size=math.Round(34*scale),weight=200,antialias=true})
 panel.Paint=function(_,w,h)
  local sy=h/864
  local contentWidth=privateMatch and w*.77 or w
  local function text(value,x,y,muted,title)
   value=value or ""
   local font=title and "GW4XClassPreviewTitle" or "GW4XClassPreviewText"
   local width=math.max(1,contentWidth-x-8*sy)
   surface.SetFont(font)
   if GW4X.Callsign and surface.GetTextSize(value)>width then
    font=GW4X.Callsign.FitFont(value,(title and 32 or 34)*scale,width,title and "clean" or nil)
   end
   local paint=title and GW4X.Callsign and GW4X.Callsign.DrawTightText or draw.SimpleText
   paint(value,font,x,y,
    muted and Color(207,208,203) or Color(245,245,240),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  end
  local function strip(y,height,r,g,b,alpha)
   if privateMatch then GW4X.MenuScene.DrawRightFade(0,y,w,height,r,g,b,alpha)
   else surface.SetDrawColor(r,g,b,alpha);surface.DrawRect(0,y,w,height) end
  end
  local function shade(y,height,alpha)
   strip(y,height,180,181,179,privateMatch and alpha+40 or alpha)
  end
  shade(0,45*sy,70) text(data.name,9*sy,22.5*sy,false,true)
  local y=45*sy
  for index,weapon in ipairs({data.primary or {},data.secondary or {}})do
   shade(y,225*sy,52)
   P.DrawCamo(GW4X.Loadouts.GetCamouflage(weapon.camo),0,y,contentWidth,225*sy,155)
   strip(y,40*sy,0,0,0,85)
   local inset=contentWidth*.255
   image(weapon.icon,inset,y+8*sy,contentWidth-inset-14*sy,207*sy,true)
   text(GW4X.UpperText(weapon.name or ""),9*sy,y+20*sy,false,true)
   if weapon.blocked then
    draw.SimpleText(T("Disabled"),"GW4XClassPreviewText",contentWidth-9*sy,y+20*sy,
     Color(207,208,203),TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
   end
   for i, mat in ipairs(weaponAttachments[index]) do
    GW4X.MenuScene.DrawImage(mat,(8+(i-1)*98)*sy,y+126*sy,90*sy,86*sy)
   end
   y=y+225*sy
  end
  shade(y,47*sy,45)
  for index,entry in ipairs({data.equipmentEntry or {name=data.equipment},data.tacticalEntry or {name=data.tactical}})do
   local x=(index-1)*contentWidth*.5
   image(entry.icon,x+8*sy,y+3*sy,38*sy,42*sy)
   text(T(entry.name),x+55*sy,y+24*sy)
  end
  y=y+47*sy
  for index=1,3 do
   local perk=data.perks and data.perks[index] or {}
   shade(y,80*sy,32)
   image(perk.icon,8*sy,y+2*sy,80*sy,76*sy)
   text(T(perk.name),98*sy,y+24*sy)
   text(T(perk.effect),98*sy,y+60*sy,true)
   y=y+80*sy
  end
  local death=data.deathstreak or {}
  shade(y,80*sy,32)
  strip(y,sy,200,200,195,70)
  image(death.icon,8*sy,y+4*sy,76*sy,72*sy)
  text(T(death.name),98*sy,y+25*sy)
 end
 return panel
end
