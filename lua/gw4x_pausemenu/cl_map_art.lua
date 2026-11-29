-- Shared mounted-map cover lookup for Private Match and Choose Map.
local A = {cache={}, overrides={}}
GW4X.MapArt = A
A.Catalog={
 {"afghan","Afghan"},{"derail","Derail"},{"estate","Estate"},{"favela","Favela"},{"highrise","Highrise"},{"invasion","Invasion"},
 {"checkpoint","Karachi"},{"quarry","Quarry"},{"rundown","Rundown"},{"rust","Rust"},{"boneyard","Scrapyard"},{"nightshift","Skidrow"},
 {"subbase","Sub Base"},{"terminal","Terminal"},{"underpass","Underpass"},{"brecourt","Wasteland"},
 {"complex","Bailout",true},{"crash","Crash",true},{"overgrown","Overgrown",true},{"compact","Salvage",true},{"storm","Storm",true},
 {"abandon","Carnival",true},{"fuel2","Fuel",true},{"strike","Strike",true},{"trailerpark","Trailer Park",true},{"vacant","Vacant",true}
}
function A.Entry(name)
 name=(name or ""):lower():gsub("^gm_",""):gsub("^ttt_",""):gsub("^mw2_",""):gsub("^mp_",""):gsub("_[va]%d.*$","")
 for _,entry in ipairs(A.Catalog)do if name==entry[1] or name==entry[2]:lower():gsub(" ","")then return entry end end
end
function A.Name(name)local entry=A.Entry(name);return entry and entry[2] or name end
function A.Get(name)
 if not isstring(name) or not name:match("^[%w_%-]+$") then return end
 name=name:lower()
 local cached=A.cache[name]
 if cached and (cached.material or RealTime()<cached.retry) then return cached.material end
 local paths={}
 if A.overrides[name] then paths[#paths+1]=A.overrides[name] end
 local entry=A.Entry(name)
 if entry then paths[#paths+1]="gw4x/pausemenu/maps/"..entry[1]..".png"end
 for _,prefix in ipairs({"maps/","maps/thumb/","vgui/maps/menu_thumb_","vgui/maps/","vgui/loadingscreen_"}) do
  for _,ext in ipairs({".png",".jpg",""}) do paths[#paths+1]=prefix..name..ext end
 end
 -- The stock map selector also uses images outside materials/.
 paths[#paths+1]="../maps/thumb/"..name..".png"
 paths[#paths+1]="../maps/"..name..".png"
 for _,path in ipairs(paths) do
  local material=Material(path,"smooth")
  if material and not material:IsError() then
   A.cache[name]={material=material};return material
  end
 end
 A.cache[name]={retry=RealTime()+30}
end
function A.Draw(material,x,y,w,h,alpha)
 if not material or material:IsError() then return false end
 local texture=material:GetTexture("$basetexture")
 local aspect=texture and texture:Width()/math.max(1,texture:Height()) or w/h
 local target=w/h
 local u,v=0,0
 if aspect>target then u=(1-target/aspect)/2 else v=(1-aspect/target)/2 end
 surface.SetMaterial(material);surface.SetDrawColor(255,255,255,alpha or 255)
 surface.DrawTexturedRectUV(x,y,w,h,u,v,1-u,1-v)
 return true
end
hook.Add("OnReloaded","GW4X.MapArt.Reload",function() A.cache={} end)
