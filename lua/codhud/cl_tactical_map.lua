-- GW4X-native terrain overview and world-coordinate mapping, shared by both maps.
-- Independent implementation informed by the supplied GMinimap (StyledStrike),
-- https://steamcommunity.com/sharedfiles/filedetails/?id=3024317004 .
-- No GMinimap UI, framework, player metatable extensions, or globals are required.
if SERVER then return end
GW4X = GW4X or {}
local MAP = GW4X.TacticalMap or {}
GW4X.TacticalMap = MAP

local caches = {
 overview = { size = 2048 },
 radar = { size = 1024 }
}
local serverBounds
local configurations = { gm_construct = { bottom = -2000, top = 3000, baseZoomRatio = 10 } }
local bounds, configuredMap
local capturing = false
local nextCapture = 1
local lastMarkers = setmetatable({}, { __mode = "k" })
local playerMaterial = Material("mw2/minimap/compassping_player.png", "smooth")
local scanMaterial = Material("mw2/minimap/minimap_scanlines.png", "smooth")
local movingScanMaterial = Material("mw2/minimap/scanlines.png", "smooth")
local noiseMaterial = Material("mw2/minimap/compass_map_dcemp_static.png", "noclamp")
local EMPTY = Color(56, 68, 64, 255)
local TINT = Color(182, 205, 190, 255)
-- Desaturate terrain before tinting; multiplying a colored capture alone leaves
-- grass/buildings visibly colored. The reference uses cool green-gray relief.
local GRADE = {
 ["$pp_colour_colour"] = 0, ["$pp_colour_contrast"] = 1.15,
 ["$pp_colour_brightness"] = 0.02,
 ["$pp_colour_addr"] = 0.02, ["$pp_colour_addg"] = 0.045, ["$pp_colour_addb"] = 0.025,
 ["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0,
 ["$pp_colour_inv"] = 0
}
local HIDE_HOOK = "GW4X.TacticalMap.CaptureOnly"

local function number(value, fallback)
 value = tonumber(value)
 if not value or value ~= value or value == math.huge or value == -math.huge then return fallback end
 return math.Clamp(value, -65536, 65536)
end

function MAP.IsCapturing() return capturing end

function MAP.Invalidate()
 bounds = nil
 for _, cache in pairs(caches) do
  cache.key, cache.pending, cache.basis, cache.retryAt = nil, nil, nil, 0
 end
end

-- Optional per-map data: minX/maxX/minY/maxY, bottom/top, baseZoomRatio,
-- and GMinimap-compatible layers/triggers. No arbitrary Lua is evaluated.
function MAP.Configure(mapName, config)
 if not isstring(mapName) or not istable(config) then return false end
 configurations[mapName] = config
 if mapName == game.GetMap() then MAP.Invalidate() end
 return true
end

local function configForMap()
 local mapName = game.GetMap()
 if configuredMap ~= mapName then
  configuredMap = mapName
  MAP.Invalidate()
  local raw = file.Read("data_static/gw4x/maps/" .. mapName .. ".json", "GAME")
  local parsed = raw and util.JSONToTable(raw)
  if istable(parsed) then configurations[mapName] = parsed end
 end
 return configurations[mapName] or {}
end

function MAP.GetBounds()
 local config = configForMap()
 if bounds then return bounds end
 local world = game.GetWorld()
 local mins, maxs
 -- IsValid(worldspawn) is false in GMod; entity zero still exposes map bounds.
 if world and world.GetModelBounds then mins, maxs = world:GetModelBounds() end
 if serverBounds and serverBounds.map == game.GetMap() then
  mins = Vector(serverBounds.minX, serverBounds.minY, serverBounds.bottom)
  maxs = Vector(serverBounds.maxX, serverBounds.maxY, serverBounds.top)
 end
 if not mins or not maxs then return end
 local minX, maxX = number(config.minX, mins.x), number(config.maxX, maxs.x)
 local minY, maxY = number(config.minY, mins.y), number(config.maxY, maxs.y)
 minX, maxX, minY, maxY = math.min(minX, maxX), math.max(minX, maxX), math.min(minY, maxY), math.max(minY, maxY)
 if maxX - minX < 1 or maxY - minY < 1 then return end
 local bottom, top = number(config.bottom, mins.z), number(config.top, maxs.z)
 bottom, top = math.min(bottom, top), math.max(bottom, top)
 bounds = {
  minX = minX, maxX = maxX, minY = minY, maxY = maxY,
  centerX = (minX + maxX) * 0.5, centerY = (minY + maxY) * 0.5,
  span = math.max(maxX - minX, maxY - minY) * 1.02,
  bottom = bottom, top = math.max(top, bottom + 1), yaw = 0
 }
 return bounds
end

function MAP.MapName()
 local name = game.GetMap()
 if CoDHUD_MapName then return CoDHUD_MapName(name) end
 return string.NiceName(string.gsub(name, "^[%a%d]+_", ""))
end

local function copyPosition(pos) return Vector(pos.x, pos.y, pos.z) end

function MAP.GetMarker(ply)
 ply = ply or LocalPlayer()
 if not IsValid(ply) then return end
 local tracked = ply
 local mode = ply:GetObserverMode()
 if mode == OBS_MODE_IN_EYE or mode == OBS_MODE_CHASE then
  local observed = ply:GetObserverTarget()
  if IsValid(observed) and observed:IsPlayer() then tracked = observed end
 end
 local alive = tracked:Alive()
 local marker = lastMarkers[tracked]
 if alive or not marker then
  marker = { position = copyPosition(tracked:GetPos()), yaw = tracked:EyeAngles().y }
  lastMarkers[tracked] = marker
 end
 return { position = marker.position, yaw = marker.yaw, dead = not alive, player = tracked, observing = tracked ~= ply }
end

local function activeHeights(marker, b)
 local config = configForMap()
 local bottom, top = b.bottom, b.top
 if marker and istable(config.triggers) and istable(config.layers) then
  local p = marker.position
  for _, trigger in ipairs(config.triggers) do
   if not istable(trigger) then continue end
   local ax, ay, az = number(trigger.ax, 0), number(trigger.ay, 0), number(trigger.az, 0)
   local bx, by, bz = number(trigger.bx, 0), number(trigger.by, 0), number(trigger.bz, 0)
   if p.x >= math.min(ax, bx) and p.x <= math.max(ax, bx)
    and p.y >= math.min(ay, by) and p.y <= math.max(ay, by)
    and p.z >= math.min(az, bz) and p.z <= math.max(az, bz) then
    local layer = config.layers[math.floor(number(trigger.layerIndex, 0))]
    if istable(layer) then bottom, top = number(layer.bottom, b.bottom), number(layer.top, b.top) end
   end
  end
 end
 return math.min(bottom, top), math.max(math.max(bottom, top), math.min(bottom, top) + 1)
end

function MAP.GetView(width, height, options)
 options = options or {}
 local b = MAP.GetBounds()
 if not b or width <= 0 or height <= 0 then return end
 local marker = options.marker or MAP.GetMarker(options.player)
 local center = options.center or (marker and marker.position)
 local full = options.full ~= false
 local units = full and b.span / math.min(width, height)
  or math.max(1, tonumber(options.unitsPerPixel) or number(configForMap().baseZoomRatio, 10))
 return {
  centerX = full and b.centerX or (center and center.x or b.centerX),
  centerY = full and b.centerY or (center and center.y or b.centerY),
  spanX = width * units, spanY = height * units,
  pixelWidth = width, pixelHeight = height,
  yaw = full and (tonumber(options.yaw) or 0) or (tonumber(options.yaw) or (marker and marker.yaw) or 0),
  marker = marker, bounds = b
 }
end

-- The capture camera looks down with Angle(90,0,0): +X is up and +Y is left.
-- Terrain UVs and every marker use exactly the same camera basis.
function MAP.WorldToUV(position, view, clamp)
 view = view or MAP.GetBounds()
 if not view or not position then return end
 local rad = math.rad(view.yaw or 0)
 local dx, dy = position.x - view.centerX, position.y - view.centerY
 local u = 0.5 + (dx * math.sin(rad) - dy * math.cos(rad)) / (view.spanX or view.span)
 local v = 0.5 - (dx * math.cos(rad) + dy * math.sin(rad)) / (view.spanY or view.span)
 local inside = u >= 0 and u <= 1 and v >= 0 and v <= 1
 if clamp then u, v = math.Clamp(u, 0, 1), math.Clamp(v, 0, 1) end
 return u, v, inside
end

function MAP.UVToWorld(u, v, view, z)
 view = view or MAP.GetBounds()
 if not view then return end
 local rad = math.rad(view.yaw or 0)
 local localX, localY = -(v - 0.5) * (view.spanY or view.span), -(u - 0.5) * (view.spanX or view.span)
 return Vector(view.centerX + localX * math.cos(rad) - localY * math.sin(rad),
  view.centerY + localX * math.sin(rad) + localY * math.cos(rad), z or 0)
end

function MAP.WorldToScreen(position, x, y, width, height, options)
 options = options or {}
 local view = options.spanX and options or MAP.GetView(width, height, options)
 local u, v, inside = MAP.WorldToUV(position, view, false)
 if not u then return end
 local sx, sy = x + u * width, y + v * height
 if options.clamp then
  local padding = math.Clamp(tonumber(options.padding) or 0, 0, math.min(width, height) / 2)
  sx, sy = math.Clamp(sx, x + padding, x + width - padding), math.Clamp(sy, y + padding, y + height - padding)
 end
 return sx, sy, inside
end

-- Clip UVs instead of letting the edge of a render target repeat or smear.
local function clip(vertices, key, edge, above)
 local result = {}
 local previous = vertices[#vertices]
 if not previous then return result end
 local previousInside = above and previous[key] >= edge or not above and previous[key] <= edge
 for _, current in ipairs(vertices) do
  local inside = above and current[key] >= edge or not above and current[key] <= edge
  if inside ~= previousInside then
   local t = (edge - previous[key]) / (current[key] - previous[key])
   result[#result + 1] = {
    x = previous.x + (current.x - previous.x) * t, y = previous.y + (current.y - previous.y) * t,
    u = previous.u + (current.u - previous.u) * t, v = previous.v + (current.v - previous.v) * t
   }
  end
  if inside then result[#result + 1] = current end
  previous, previousInside = current, inside
 end
 return result
end

function MAP.TerrainPolygon(x, y, width, height, view, captureBasis)
 local vertices = {}
 for _, corner in ipairs({ {0,0}, {1,0}, {1,1}, {0,1} }) do
  local point = MAP.UVToWorld(corner[1], corner[2], view)
  local u, v = MAP.WorldToUV(point, captureBasis or view.bounds)
  vertices[#vertices + 1] = { x = x + corner[1] * width, y = y + corner[2] * height, u = u, v = v }
 end
 vertices = clip(vertices, "u", 0, true)
 vertices = clip(vertices, "u", 1, false)
 vertices = clip(vertices, "v", 0, true)
 return clip(vertices, "v", 1, false)
end

function MAP.MarkerDirection(yaw, view)
 local rad = math.rad(yaw - (view.yaw or 0))
 local dx = -math.sin(rad) * (view.pixelWidth or view.spanX) / view.spanX
 local dy = -math.cos(rad) * (view.pixelHeight or view.spanY) / view.spanY
 local length = math.sqrt(dx * dx + dy * dy)
 return dx / length, dy / length
end

local function drawMarker(marker, x, y, width, height, view, options)
 if not marker or options.hideDead and marker.dead then return end
 local u, v = MAP.WorldToUV(marker.position, view, true)
 local size = math.Clamp(tonumber(options.markerSize) or math.min(width, height) * 0.066, 12, 42)
 local half = size * 0.5
 local cx = math.Clamp(x + u * width, x + half, x + width - half)
 local cy = math.Clamp(y + v * height, y + half, y + height - half)
 local dx, dy = MAP.MarkerDirection(marker.yaw, view)
 surface.SetDrawColor(255, 255, 255, marker.dead and 120 or 255)
 if not playerMaterial:IsError() then
  surface.SetMaterial(playerMaterial)
  local rx, ry = -dy, dx
  local vertices = {}
  for _, c in ipairs({{-1,1,0,0}, {1,1,1,0}, {1,-1,1,1}, {-1,-1,0,1}}) do
   vertices[#vertices + 1] = { x = cx + (rx * c[1] + dx * c[2]) * half,
    y = cy + (ry * c[1] + dy * c[2]) * half, u = c[3], v = c[4] }
  end
  surface.DrawPoly(vertices)
 else
  draw.NoTexture()
  surface.SetDrawColor(255, 239, 94, marker.dead and 120 or 255)
  surface.DrawPoly({ {x=cx+dx*half,y=cy+dy*half}, {x=cx-dx*half-dy*half*0.6,y=cy-dy*half+dx*half*0.6},
   {x=cx-dx*half+dy*half*0.6,y=cy-dy*half-dx*half*0.6} })
 end
end

local function requestCapture(view, full)
 local cache = full and caches.overview or caches.radar
 local bottom, top = activeHeights(view.marker, view.bounds)
 local b = view.bounds
 local centerX, centerY, span = b.centerX, b.centerY, b.span
 if not full then
  local area = math.max(view.spanX, view.spanY)
  local step = area * 0.5
  centerX = math.floor(view.centerX / step + 0.5) * step
  centerY = math.floor(view.centerY / step + 0.5) * step
  span = area * 2
 end
 local basis = { centerX = centerX, centerY = centerY, span = span, yaw = 0 }
 local key = table.concat({game.GetMap(), centerX, centerY, span, bottom, top}, ":")
 if cache.key ~= key then
  cache.pending = { key = key, basis = basis, bottom = bottom, top = top }
 end
 return cache
end

function MAP.DrawScanlines(x, y, width, height)
 if height <= 0 then return end
 if not scanMaterial:IsError() then
  surface.SetMaterial(scanMaterial)
  surface.SetDrawColor(255, 255, 255, 100)
  surface.DrawTexturedRect(x, y, width, height)
 end
 if movingScanMaterial:IsError() then return end
 local offset = (CurTime() * 48) % height
 local fraction = offset / height
 surface.SetMaterial(movingScanMaterial)
 surface.SetDrawColor(255, 255, 255, 255)
 surface.DrawTexturedRectUV(x, y, width, height - offset, 0, fraction, 1, 1)
 if offset > 0 then
  surface.DrawTexturedRectUV(x, y + height - offset, width, offset, 0, 0, 1, fraction)
 end
end

function MAP.DrawJammed(x, y, width, height, ply)
 if not IsValid(ply) then return false end
 local strength = ply:GetNW2Int("GW4X_ScrambleStrength", 0)
 if GW4X.Killstreaks and GW4X.Killstreaks.Effect(ply, "jam") then strength = 16 end
 if strength <= 0 then return false end
 surface.SetDrawColor(41, 44, 40, 255)
 surface.DrawRect(x, y, width, height)
 if not noiseMaterial:IsError() then
  local frame = math.floor(CurTime() * 20)
  local u, v = (frame * 7 % 31) / 31, (frame * 11 % 29) / 29
  surface.SetMaterial(noiseMaterial)
  surface.SetDrawColor(216, 221, 210, 240 * strength / 16)
  surface.DrawTexturedRectUV(x, y, width, height, u, v, u + 1, v + 1)
 end
 return true
end

function MAP.Draw(x, y, width, height, options)
 if capturing or width <= 0 or height <= 0 then return false end
 options = options or {}
 local ply = options.player or LocalPlayer()
 if not options.ignoreJamming and MAP.DrawJammed(x, y, width, height, ply) then return true end
 local view = MAP.GetView(width, height, options)
 if not view then return false end
 -- One capture per map/layer serves both views; the radar never re-renders the world as the player moves.
 local cache = requestCapture(view, true)
 local alpha=math.Clamp(tonumber(options.alpha)or(options.full~=false and 185 or 200),0,255)
 if not (cache.material and cache.basis)then
  local color=options.background or EMPTY
  surface.SetDrawColor(color.r,color.g,color.b,alpha)
  surface.DrawRect(x,y,width,height)
 end
 if cache.material and cache.basis then
  local poly = MAP.TerrainPolygon(x, y, width, height, view, cache.basis)
  if #poly >= 3 then
   cache.material:SetTexture("$basetexture", cache.texture)
   surface.SetMaterial(cache.material)
   local color=options.color or TINT
   surface.SetDrawColor(color.r,color.g,color.b,alpha*(color.a or 255)/255)
   surface.DrawPoly(poly)
   if cache.outlines then
    surface.SetMaterial(cache.outlines);surface.SetDrawColor(255,255,255,alpha)
    surface.DrawPoly(poly)
   end
  end
 end
 if not options.terrainOnly then
  if options.scanlines ~= false then MAP.DrawScanlines(x, y, width, height) end
  drawMarker(view.marker, x, y, width, height, view, options)
  if GW4X.Killstreaks and GW4X.Killstreaks.DrawMapMarkers then
   if options.supportTarget and GW4X.Killstreaks.DrawUAVSweep then
    GW4X.Killstreaks.DrawUAVSweep(x,y,width,height,view,ply,math.min(width,height)*.029,nil,true)
   end
   GW4X.Killstreaks.DrawMapMarkers(x,y,width,height,view,ply)
  end
 end
 return true, view
end

local function hideWhileCapturing() if capturing then return true end end
for _, event in ipairs({ "PreDrawSkyBox", "PreDraw2DSkyBox", "PrePlayerDraw", "PreDrawViewModel" }) do
 hook.Add(event, HIDE_HOOK, hideWhileCapturing)
end

local function capture(cache, kind, request)
 local pushed, filterMin, filterMag = 0, false, false
 local oldClip, oldEyePos, halo
 local hooks = hook.GetTable()
 local effects = hooks.PostDrawEffects
 if effects then halo = effects.RenderHalos end
 capturing = true
 local ok, err = xpcall(function()
  -- RGB/separate depth isolates scene alpha; vertex alpha controls only the UI.
  cache.rawTexture = cache.rawTexture or GetRenderTargetEx("GW4X_Terrain_v2_" .. kind,
   cache.size, cache.size, RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_SEPARATE,
   bit.bor(2, 4, 8, 256, 512, 65536), 0, IMAGE_FORMAT_RGB888)
  cache.texture = cache.texture or GetRenderTargetEx("GW4X_MW2Terrain_v1_" .. kind,
   cache.size, cache.size, RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_SEPARATE,
   bit.bor(2, 4, 8, 256, 512, 65536), 0, IMAGE_FORMAT_RGB888)
  cache.material = cache.material or CreateMaterial("GW4X_TerrainMaterial_v4_" .. kind, "UnlitGeneric", {
   ["$basetexture"] = cache.texture:GetName(), ["$ignorez"] = "1", ["$nolod"] = "1",
   ["$vertexcolor"] = "1", ["$vertexalpha"] = "1", ["$translucent"] = "1"
  })
  cache.material:SetTexture("$basetexture", cache.texture)
  cache.grade = cache.grade or CreateMaterial("GW4X_MapGrade_v1_" .. kind, "g_colourmodify", {
   ["$fbtexture"] = cache.rawTexture:GetName(), ["$ignorez"] = "1"
  })
  cache.grade:SetTexture("$fbtexture", cache.rawTexture)
  -- Set all values explicitly; neither the user's color-mod settings nor a
  -- previous caller's material values can leak into this private filter.
  for key, value in pairs(GRADE) do cache.grade:SetFloat(key, value) end
  oldEyePos = EyePos
  local eye = oldEyePos()
  EyePos = function() return eye end
  if halo then hook.Remove("PostDrawEffects", "RenderHalos") end
  oldClip = DisableClipping(true)
  render.PushRenderTarget(cache.rawTexture, 0, 0, cache.size, cache.size)
  pushed = pushed + 1
  render.SetScissorRect(0, 0, 0, 0, false)
  render.SetStencilEnable(false)
  render.OverrideAlphaWriteEnable(true, false)
  render.OverrideColorWriteEnable(true, true)
  render.SetLightingMode(1)
  render.SetColorMaterial()
  render.Clear(EMPTY.r, EMPTY.g, EMPTY.b, 255, true, true)
  render.PushFilterMin(1) filterMin = true
  render.PushFilterMag(1) filterMag = true
  local b, offset = request.basis, 50000
  local half = b.span * 0.5
  render.RenderView({
   origin = Vector(b.centerX, b.centerY, request.top + offset), angles = Angle(90, 0, 0),
   x = 0, y = 0, w = cache.size, h = cache.size, znear = offset, zfar = offset + request.top - request.bottom,
   drawhud = false, drawmonitors = false, drawviewmodel = false, dopostprocess = false, viewid = 2,
   ortho = { left = -half, right = half, top = -half, bottom = half }
  })
  -- One GPU color pass per refreshed capture, with distinct input/output
  -- textures. It never reads or modifies the main framebuffer or marker art.
  render.PushRenderTarget(cache.texture, 0, 0, cache.size, cache.size)
  pushed = pushed + 1
  render.SetLightingMode(0)
  render.Clear(EMPTY.r, EMPTY.g, EMPTY.b, 255, true, true)
  render.SetMaterial(cache.grade)
  render.DrawScreenQuad()
  cache.edges=cache.edges or CreateMaterial("GW4X_MapEdges_"..kind,Material("pp/sobel"):GetShader(),{})
  cache.edges:SetTexture("$fbtexture",cache.rawTexture)
  cache.edges:SetFloat("$threshold",.11)
  cache.edgeTexture=cache.edgeTexture or GetRenderTargetEx("GW4X_MapEdgesRT_"..kind,cache.size,cache.size,RT_SIZE_LITERAL,MATERIAL_RT_DEPTH_SEPARATE,bit.bor(2,4,8,256,512,65536),0,IMAGE_FORMAT_RGB888)
  cache.outlines=cache.outlines or CreateMaterial("GW4X_MapOutline_"..kind,"UnlitGeneric",{
   ["$basetexture"]=cache.edgeTexture:GetName(),["$additive"]=1,["$ignorez"]=1,["$vertexcolor"]=1,["$vertexalpha"]=1})
  render.PushRenderTarget(cache.edgeTexture,0,0,cache.size,cache.size);pushed=pushed+1
  render.Clear(0,0,0,255,true,true)
  render.SetMaterial(cache.edges);render.DrawScreenQuad()
 end, debug.traceback)
 -- Always unwind the temporary capture state, including failed RenderView calls.
 if filterMag then render.PopFilterMag() end
 if filterMin then render.PopFilterMin() end
 render.SetLightingMode(0)
 render.OverrideAlphaWriteEnable(false)
 render.OverrideColorWriteEnable(false)
 render.OverrideBlend(false)
 render.SetStencilEnable(false)
 for _ = 1, pushed do render.PopRenderTarget() end
 if oldClip ~= nil then DisableClipping(oldClip) end
 if oldEyePos then EyePos = oldEyePos end
 if halo then hook.Add("PostDrawEffects", "RenderHalos", halo) end
 capturing = false
 if ok then
  cache.key, cache.basis, cache.error = request.key, request.basis, nil
  cache.count = (cache.count or 0) + 1
 else
  cache.retryAt, cache.error = RealTime() + 5, tostring(err)
  ErrorNoHalt("[GW4X] " .. kind .. " terrain capture failed: " .. tostring(err) .. "\n")
 end
 return ok
end

hook.Add("PreRender", "GW4X.TacticalMap.Terrain", function()
 if capturing or render.GetRenderTarget() ~= nil then return end
 -- Bound work to one capture per frame; HUD and overview retain separate
 -- resolutions/coverage, so opening pause cannot blur the live radar.
 local kinds = {"radar", "overview"}
 for offset = 0, 1 do
  local index = (nextCapture + offset - 1) % 2 + 1
  local kind = kinds[index]
  local cache = caches[kind]
  if cache.pending and RealTime() >= (cache.retryAt or 0) then
   local request = cache.pending
   cache.pending = nil
   if not capture(cache, kind, request) then cache.pending = request end
   nextCapture = index % 2 + 1
   return
  end
 end
end)

function MAP.GetCaptureTexture(kind, unfiltered)
 local cache = caches[kind or "overview"]
 return cache and (unfiltered and cache.rawTexture or cache.texture)
end
function MAP.GetStatus()
 local result = { map = game.GetMap(), capturing = capturing, bounds = MAP.GetBounds(), style = "mw2_green_gray" }
 for kind, cache in pairs(caches) do
  result[kind] = { ready = cache.basis ~= nil, captures = cache.count or 0,
   pending = cache.pending ~= nil, error = cache.error, size = cache.size }
 end
 return result
end
concommand.Add("gw4x_map_refresh", MAP.Invalidate)

net.Receive("GW4X_MapBounds", function()
 local data = { map = net.ReadString() }
 data.minX, data.maxX, data.minY, data.maxY = net.ReadFloat(), net.ReadFloat(), net.ReadFloat(), net.ReadFloat()
 data.bottom, data.top = net.ReadFloat(), net.ReadFloat()
 if data.map ~= game.GetMap() then return end
 serverBounds = data
 MAP.Invalidate()
end)
hook.Add("InitPostEntity", "GW4X.TacticalMap.RequestBounds", function()
 net.Start("GW4X_MapBoundsRequest")
 net.SendToServer()
end)
timer.Simple(0, function()
 if not IsValid(LocalPlayer()) then return end
 net.Start("GW4X_MapBoundsRequest")
 net.SendToServer()
end)

hook.Add("InitPostEntity", "GW4X.TacticalMap.Bounds", MAP.Invalidate)
hook.Add("PostCleanupMap", "GW4X.TacticalMap.Refresh", MAP.Invalidate)
hook.Add("Think", "GW4X.TacticalMap.TrackPlayer", function() MAP.GetMarker(LocalPlayer()) end)

-- Small compatibility surface for the existing MW2 HUD's radar layout code.
-- Both views use this module's capture pipeline and coordinate transform.
function MAP.CreateRadar()
 local radar = { x = 0, y = 0, w = 224, h = 224, ratio = 10, origin = Vector(), rotation = Angle() }
 function radar:SetDimensions(x, y, width, height) self.x, self.y, self.w, self.h = x, y, width, height end
 function radar:UpdateLayout() end
 function radar:Draw()
  local _, view = MAP.Draw(self.x, self.y, self.w, self.h, { full = false, player = LocalPlayer(),
   center = self.origin, marker=self.marker,yaw = self.rotation.y, unitsPerPixel = self.ratio,
   terrainOnly = true, ignoreJamming = true, alpha=200 })
  self.view = view
 end
 function radar:WorldToLocal(position, angle)
  local view = self.view or MAP.GetView(self.w, self.h, { full = false, center = self.origin,
   yaw = self.rotation.y, unitsPerPixel = self.ratio })
  if not view then return end
  local u, v = MAP.WorldToUV(position, view, true)
  return self.x + u * self.w, self.y + v * self.h, (angle and angle.y or 0) - self.rotation.y
 end
 return radar
end

return MAP
