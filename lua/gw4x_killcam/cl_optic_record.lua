-- Observe only MWC's sight draw calls; restore every temporary draw wrapper.
local K=GW4X.Killcam
local D=K.Detail
local saved={}
local wrappers={}
local function colour(a,b,c,d)
 if istable(a) then return {a.r or a[1] or 255,a.g or a[2] or 255,a.b or a[3] or 255,a.a or a[4] or 255} end
 return {a or 255,b or 255,c or 255,d or 255}
end
local function capture(previous,sight,weapon,...)
 if K.IsActive() or not IsValid(weapon) or weapon:GetOwner()~=LocalPlayer() then return previous(sight,weapon,...) end
 local frame=FrameNumber()
 if saved.frame~=frame or saved.weapon~=weapon then saved={frame=frame,weapon=weapon,quads={},materials={},seen={}} end
 local native={material=surface.SetMaterial,color=surface.SetDrawColor,rect=surface.DrawTexturedRectRotated,
  noTexture=draw.NoTexture,worldMaterial=render.SetMaterial,quad=render.DrawQuadEasy}
 local material,worldMaterial,tint=nil,nil,{255,255,255,255}
 local function push(mat,x,y,w,h,rot,rgba)
  if #saved.quads>=12 then return end
  local path=mat and mat:GetName() or ""
  if path~="" and not D.SafePath(path) then return end
  if mat and not saved.seen[path] then
   local texture=mat:GetTexture("$basetexture")
   local name=texture and texture:GetName()
   if name and D.SafePath(name) and name:sub(1,3)~="_rt" then
    saved.materials[#saved.materials+1]={path,name,mat:GetInt("$additive")==1,mat:GetInt("$alphatest")==1}
    saved.seen[path]=true
   end
  end
  saved.quads[#saved.quads+1]={path,x/ScrW(),y/ScrH(),w/ScrW(),h/ScrH(),rot or 0,
   rgba[1],rgba[2],rgba[3],rgba[4]}
 end
 surface.SetMaterial=function(mat)material=mat;return native.material(mat)end
 surface.SetDrawColor=function(...)tint=colour(...);return native.color(...)end
 draw.NoTexture=function()material=nil;return native.noTexture()end
 surface.DrawTexturedRectRotated=function(x,y,w,h,rot)
  push(material,x,y,w,h,rot,tint);return native.rect(x,y,w,h,rot)
 end
 render.SetMaterial=function(mat)worldMaterial=mat;return native.worldMaterial(mat)end
 render.DrawQuadEasy=function(pos,normal,w,h,c,rot)
  local screen=pos:ToScreen()
  local view=render.GetViewSetup()
  local right=(pos+view.angles:Right()*w*.5):ToScreen()
  local top=(pos+view.angles:Up()*h*.5):ToScreen()
  if screen.visible and right.visible and top.visible then
   push(worldMaterial,screen.x,screen.y,math.Distance(screen.x,screen.y,right.x,right.y)*2,
    math.Distance(screen.x,screen.y,top.x,top.y)*2,rot,colour(c))
  end
  return native.quad(pos,normal,w,h,c,rot)
 end
 local args={...}
 local ok,err=xpcall(function()previous(sight,weapon,unpack(args))end,debug.traceback)
 surface.SetMaterial,surface.SetDrawColor,surface.DrawTexturedRectRotated=native.material,native.color,native.rect
 draw.NoTexture,render.SetMaterial,render.DrawQuadEasy=native.noTexture,native.worldMaterial,native.quad
 if not ok then ErrorNoHalt("[GW4X] Sight recording: "..tostring(err).."\n") end
end
local function install()
 if not mwc_scopes then return end
 for _,name in ipairs({"DrawReticle","DrawCollimatedDot"}) do
  local original=mwc_scopes[name]
  if isfunction(original) and original~=wrappers[name] then
   local bridge=function(...)return capture(original,...)end
   wrappers[name]=bridge;mwc_scopes[name]=bridge
  end
 end
end
function D.OpticQuads(weapon)
 if saved.frame==FrameNumber() and saved.weapon==weapon then return saved.quads end
 return {}
end
function D.OpticMaterials(weapon)
 if saved.frame==FrameNumber() and saved.weapon==weapon then return saved.materials end
 return {}
end
timer.Create("GW4X.Killcam.OpticRecord",1,0,install)
hook.Add("InitPostEntity","GW4X.Killcam.OpticRecord",install)
