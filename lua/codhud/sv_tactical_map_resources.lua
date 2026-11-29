-- Both map sizes share the HUD's existing MW2 marker and scanline art.
if not SERVER then return end
resource.AddSingleFile("materials/mw2/minimap/compassping_player.png")
resource.AddSingleFile("materials/mw2/minimap/minimap_scanlines.png")
resource.AddSingleFile("materials/mw2/minimap/scanlines.png")
resource.AddSingleFile("materials/mw2/minimap/compass_map_dcemp_static.png")

-- Optional map-specific height/layer data. No standalone GMinimap is required.
for _, name in ipairs(file.Find("data_static/gw4x/maps/*.json", "GAME")) do
 resource.AddSingleFile("data_static/gw4x/maps/" .. name)
end

-- Derive useful terrain heights from playable spawns, rather than treating the
-- detached 3D skybox as a floor/ceiling. Clients use the same authoritative data.
util.AddNetworkString("GW4X_MapBounds")
util.AddNetworkString("GW4X_MapBoundsRequest")
local mapBounds
local function calculateBounds()
 local world = game.GetWorld()
 -- The world entity is entity zero and fails IsValid despite usable bounds.
 if not world or not world.GetModelBounds then return end
 local mins, maxs = world:GetModelBounds()
 if not mins or not maxs or maxs.x <= mins.x or maxs.y <= mins.y then return end
 local spawns, seen = {}, {}
 for _, class in ipairs({"info_player_start", "info_player_deathmatch", "info_player_counterterrorist",
  "info_player_terrorist", "info_player_combine", "info_player_rebel"}) do
  for _, ent in ipairs(ents.FindByClass(class)) do
   if not seen[ent] then spawns[#spawns + 1], seen[ent] = ent, true end
  end
 end
 local ignored, bottom, top = ents.GetAll(), nil, nil
 local function heights(position, distance)
  local up = util.TraceLine({start=position, endpos=position+Vector(0,0,distance), filter=ignored,
   mask=MASK_SOLID_BRUSHONLY, collisiongroup=COLLISION_GROUP_WORLD, ignoreworld=false})
  local down = util.TraceLine({start=position, endpos=position-Vector(0,0,distance), filter=ignored,
   mask=MASK_SOLID_BRUSHONLY, collisiongroup=COLLISION_GROUP_WORLD, ignoreworld=false})
  return up.Hit and up.HitPos.z or maxs.z, down.Hit and down.HitPos.z or mins.z
 end
 for _, ent in ipairs(spawns) do
  local high, low = heights(ent:GetPos()+Vector(0,0,32),50000)
  top, bottom = math.max(top or high,high), math.min(bottom or low,low)
 end
 bottom, top = (bottom or mins.z)-1000, (top or maxs.z)+1000
 local sky = ents.FindByClass("sky_camera")[1]
 if IsValid(sky) then
  local high, low = heights(sky:GetPos(),5000)
  local middle = (high+low)*0.5
  if middle > top then top = math.min(top,low) end
  if middle < bottom then bottom = math.max(bottom,high+100) end
 end
 mapBounds = {map=game.GetMap(),minX=mins.x,maxX=maxs.x,minY=mins.y,maxY=maxs.y,
  bottom=math.Clamp(bottom,-65536,65536),top=math.Clamp(top,-65536,65536)}
end
hook.Add("InitPostEntity", "GW4X.TacticalMap.ServerBounds", calculateBounds)
hook.Add("PostCleanupMap", "GW4X.TacticalMap.ServerRefresh", function() mapBounds=nil calculateBounds() end)
net.Receive("GW4X_MapBoundsRequest", function(_, ply)
 if not IsValid(ply) or CurTime() < (ply.GW4XMapBoundsAt or 0) then return end
 ply.GW4XMapBoundsAt = CurTime()+1
 if not mapBounds then calculateBounds() end
 if not mapBounds then return end
 net.Start("GW4X_MapBounds")
 net.WriteString(mapBounds.map)
 for _, key in ipairs({"minX","maxX","minY","maxY","bottom","top"}) do net.WriteFloat(mapBounds[key]) end
 net.Send(ply)
end)
