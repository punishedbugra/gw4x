local deaths = {}
hook.Remove("DrawOverlay", "GW4X.TargetID.ReplayDeath")

net.Receive("GW4X_FriendlyDeath", function()
 deaths[#deaths + 1] = {pos = net.ReadVector(), time = CurTime()}
end)

hook.Add("PostCleanupMap", "GW4X.TargetID.Clear", function() deaths = {} end)

local function enabled()
 local menu = GW4X and GW4X.CODPauseMenu
 return GetConVar("cl_drawhud"):GetBool() and not GetConVar("codhud_quickdisable_hud"):GetBool()
  and not (menu and menu.IsOpen and menu.IsOpen())
end

local function inFrame(point, width, height)
 return point.visible and point.x >= 0 and point.x <= width and point.y >= 0 and point.y <= height
end

local function drawDeaths()
 if #deaths == 0 then return end
 local view = render.GetViewSetup() or {}
 local origin = view.origin or EyePos()
 local forward = (view.angles or EyeAngles()):Forward()
 for i = #deaths, 1, -1 do
  local marker = deaths[i]
  local elapsed = CurTime() - marker.time
  if elapsed >= 3.7 then
   table.remove(deaths, i)
  elseif forward:Dot(marker.pos - origin) > 0 and inFrame(marker.pos:ToScreen(), ScrW(), ScrH()) then
   CoDHUD.mw2.DeathIcon(marker, elapsed)
  end
 end
end

hook.Add("HUDPaint", "MW2_Target_Detection", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
 if CoDHUD.InReplay or not enabled() then return end
 if GW4X.Killstreaks and GW4X.Killstreaks.ActiveGunship and GW4X.Killstreaks.ActiveGunship() then return end
 if GetConVar("codhud_enable_deathicon"):GetBool() then drawDeaths() end
 local ply = LocalPlayer()
 if not IsValid(ply) or not ply:Alive() or not GetConVar("codhud_enable_iff"):GetBool() then return end

 local view = render.GetViewSetup() or {}
 local origin = view.origin or ply:GetShootPos()
 local facing = (view.angles or ply:EyeAngles()):Forward()
 local width, height = ScrW(), ScrH()
 local function drawTarget(ent, friendly)
  local center = ent:WorldSpaceCenter()
  if facing:Dot(center - origin) <= 0 then return end
  local top = ent:GetPos() + Vector(0, 0, ent:OBBMaxs().z + 10)
  local point = top:ToScreen()
  if friendly then
   local centerPoint = center:ToScreen()
   if not inFrame(point, width, height) and not inFrame(centerPoint, width, height) then return end
   local function visible(position)
    local trace = util.TraceLine({start = origin, endpos = position, filter = ply, mask = MASK_SHOT})
    return not trace.Hit or trace.Entity == ent
   end
   if not visible(center) and not visible(top) then return end
  end
  point.x = math.Clamp(point.x, 4, width - 4)
  point.y = math.Clamp(point.y, 24, height - 8)
  local name = ent:IsPlayer() and ent:Nick() or language.GetPhrase(ent:GetClass())
  local level,prestige
  if ent:IsPlayer() then
   level,prestige = CalculateLevelFromXP(ent:GetNW2Float("CoDHUD_XP", 0), "mw2"),ent:GetNW2Int("CoDHUD_Prestige", 0)
  elseif name == ent:GetClass() then
   name = name:gsub("^npc_", ""):gsub("_", " ")
  end
  local scale = 1 - .4 * math.Clamp((origin:Distance(center) - 500) / 300, 0, 1)
  CoDHUD.mw2.IFF(name, scale, point, friendly, friendly and 255 or 175, level, prestige)
 end

 for _, teammate in player.Iterator() do
  if teammate ~= ply and teammate:Alive() and CoDHUD.Factions.Relation(ply, teammate) == "friendly" then
   drawTarget(teammate, true)
  end
 end
 local aimed = util.TraceLine({start = origin, endpos = origin + facing * 32768, filter = ply, mask = MASK_SHOT}).Entity
 if IsValid(aimed) and aimed:Health() > 0 and (aimed:IsPlayer() or aimed:IsNPC() or aimed:IsNextBot())
  and CoDHUD.Factions.Relation(ply, aimed) ~= "friendly"
         and not (GW4X.Loadouts and GW4X.Loadouts.HasPerk and GW4X.Loadouts.HasPerk(aimed, "coldblooded", true)) then
  drawTarget(aimed, false)
 end
end)
