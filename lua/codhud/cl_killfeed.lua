---- [ CLIENT KILLFEED ] ----

-- ==========================================
-- CONFIGURATION & TINKERING
-- ==========================================
local CFG = {
    MAX_MESSAGES = 6,
    LIFETIME = 6,
}

local KillFeed = {}
local causes={}
local specialIcons = {CoDHUD_MW2_Suicide = true, CoDHUD_MW2_Headshot = true, weapon_gw4x_quickknife = true}
for _,name in ipairs({"headshot","falling","crush","impale"}) do
 killicon.Add("GW4X_"..name,"gw4x/deaths/death_"..name..".png",color_white)
 specialIcons["GW4X_" .. name] = true
end

local aerialIcons = {}
for _, name in ipairs({"heli", "harrier", "nuke", "airstrike", "pavelow", "hellfire_missile", "ac130", "sentry"}) do
 local key = "GW4X_" .. name
 killicon.Add(key, "gw4x/killstreaks/support/death_" .. name .. ".png", color_white)
 specialIcons[key], aerialIcons[name] = true, key
end
-- Fallbacks when no cause arrives for a row, so the raw entity classes always have an icon.
for class, icon in pairs({gw4x_streak_missile = "GW4X_airstrike", gw4x_streak_aircraft = "GW4X_heli", gw4x_streak_sentry = "GW4X_sentry"}) do
 killicon.AddAlias(class, icon)
 specialIcons[class] = true
end
killicon.AddAlias("gw4x_equipment_projectile", "gw4x_equipment_frag")

local function causeIcon(cause)
 local equipment = cause:match("^equipment:(.+)$")
 if equipment then return killicon.Exists("gw4x_equipment_" .. equipment) and "gw4x_equipment_" .. equipment or nil end
 return aerialIcons[cause] or cause ~= "" and "GW4X_" .. cause or nil
end

-- The native renderer owns registration, font sizes and atlas coordinates.
-- Override its drawing only for this call, so other HUDs keep their styling.
local mirror = Matrix()
local mirroredScale = Vector(-1, 1, 1)
function CoDHUD.DrawKillfeedIcon(x, y, name, alpha, width, pickup)
    if not pickup and (specialIcons[name] or string.StartWith(name, "gw4x_equipment_")) then
        killicon.Render(x, y, name, alpha, false)
        return
    end
    local setColor, setTextColor = surface.SetDrawColor, surface.SetTextColor
    local rect, uv, text = surface.DrawTexturedRect, surface.DrawTexturedRectUV, surface.DrawText
    surface.SetDrawColor = function() setColor(255, 255, 255, alpha) end
    surface.SetTextColor = function() setTextColor(255, 255, 255, alpha) end
    local pushed = false
    if not pickup then
      surface.DrawTexturedRect = function(a,b,w,h) uv(a,b,w,h,1,0,0,1) end
      surface.DrawTexturedRectUV = function(a,b,w,h,u1,v1,u2,v2) uv(a,b,w,h,u2,v1,u1,v2) end
      surface.DrawText = function(value)
        mirror:Identity()
        mirror:SetTranslation(Vector(x * 2 + width, 0, 0))
        mirror:SetScale(mirroredScale)
        cam.PushModelMatrix(mirror, true)
        pushed = true
        text(value)
        cam.PopModelMatrix()
        pushed = false
      end
    end
    local ok, err = pcall(killicon.Render, x, y, name, alpha, false)
    if pushed then cam.PopModelMatrix() end
    surface.SetDrawColor, surface.SetTextColor = setColor, setTextColor
    surface.DrawTexturedRect, surface.DrawTexturedRectUV, surface.DrawText = rect, uv, text
    if not ok then ErrorNoHalt(tostring(err) .. "\n") end
end
local lastCause
net.Receive("GW4X_DeathCause",function()
 local victim,cause=net.ReadEntity(),net.ReadString()
 local now=CurTime()
 -- A killed NPC is often gone before this arrives: keep the cause for the row of that death anyway.
 lastCause={cause,now}
 if not IsValid(victim) then return end
 causes[victim]={cause,now}
 local weapon = cause:StartWith("equipment:") and causeIcon(cause) or aerialIcons[cause]
 if weapon then
  for i=#KillFeed,1,-1 do
   local row=KillFeed[i]
   if now-row.spawnTime>1 then break end
   if row.victimEnt==victim then row.weaponClass=weapon;break end
  end
 end
end)

-- [[ SUPPRESSION OF DEFAULT HUD ]]
hook.Add("HUDShouldDraw", "CoDHUD_Killfeed_HideDefault", function(name)
	if (not GetConVar("codhud_enable_killfeed"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end
    if name == "CHudDeathNotice" then return false end
end)

hook.Add("DrawDeathNotice", "CoDHUD_Killfeed_ForceSuppression", function()
	if (not GetConVar("codhud_enable_killfeed"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end
    return false
end)

-- [[ NETWORKING ]]
hook.Add("AddDeathNotice", "CoDHUD_Killfeed_Core", function(attacker, team1, inflictor, victim, team2, flags)

    local ct = CurTime()

    local aEnt = IsValid(attacker) and attacker or nil
    local vEnt = IsValid(victim) and victim or nil
	local suicided = nil
	
	local isHeadshot = false

    -- fallback: try resolving players by name (IMPORTANT)
    if !(aEnt) or isstring(aEnt) then
        aEnt = nil
        for _, ply in player.Iterator() do
            if ply:Nick() == attacker then
                aEnt = ply
                break
            end
        end
    end

    if !(vEnt) or isstring(vEnt) then
        vEnt = nil
        for _, ply in player.Iterator() do
            if ply:Nick() == victim then
                vEnt = ply
                break
            end
        end
    end

	local recorded=vEnt and causes[vEnt]
	-- NPC rows name the victim by class ("#npc_..."): match the newest cause for an NPC of that class.
	if not recorded and isstring(victim) and victim:sub(1,1)=="#" then
	 for ent,entry in pairs(causes) do
	  if IsValid(ent) and ent:IsNPC() and ent:GetClass()==victim:sub(2) and (not recorded or entry[2]>recorded[2]) then recorded=entry end
	 end
	end
	if not recorded and (inflictor=="gw4x_streak_missile" or inflictor=="gw4x_streak_aircraft") then recorded=lastCause end
	local cause=recorded and CurTime()-recorded[2]<1 and recorded[1] or ""
	inflictor=causeIcon(cause) or inflictor
	if cause=="falling" or cause=="crush" and (not aEnt or aEnt==vEnt) then attacker="" end
	if ( inflictor == "suicide" ) then
		attacker = ""
		suicided = true
	end

    table.insert(KillFeed, {
        type = "kill",

        attackerName = isstring(attacker) and attacker or (IsValid(aEnt) and aEnt:Nick() or "World"),
        victimName   = isstring(victim) and victim or (IsValid(vEnt) and vEnt:Nick() or "Unknown"),

        attackerEnt = aEnt,
        victimEnt = vEnt,

        weaponClass = suicided and "CoDHUD_MW2_Suicide" or inflictor,

        spawnTime = ct,
        dieTime = ct + CFG.LIFETIME,
		isHeadshot = isHeadshot
    })

    if #KillFeed > CFG.MAX_MESSAGES then
        table.remove(KillFeed, 1)
    end

end)

-- Meta Events
gameevent.Listen("player_connect")
hook.Add("player_connect", "CoDHUD_Feed_Join", function(data)
    table.insert(KillFeed, { 
		type = "meta", 
		msg = string.format( language.GetPhrase(CoDHUD[CoDHUD_GetHUDType()].TextStrings.connected or "MW2_MP_CONNECTED"), data.name ), 
		spawnTime = CurTime(), 
		dieTime = CurTime() + CFG.LIFETIME
	})
end)

gameevent.Listen("player_disconnect")
hook.Add("player_disconnect", "CoDHUD_Feed_Leave", function(data)
    table.insert(KillFeed, {
		type = "meta",
		msg = string.format( language.GetPhrase(CoDHUD[CoDHUD_GetHUDType()].TextStrings.leftgame or "MW2_EXE_LEFTGAME"), data.name ),
		spawnTime = CurTime(),
		dieTime = CurTime() + CFG.LIFETIME
	})
end)

net.Receive("CoDHUD_PlayerAutoBalanced", function()
	local textstr = net.ReadString()
	local plrname = net.ReadString()
	local faction = net.ReadString()
	
	timer.Simple( 0.1, function()
		table.insert(KillFeed, {
			type = "meta",
			msg = string.format( language.GetPhrase(textstr), plrname, language.GetPhrase(faction) ),
			spawnTime = CurTime(),
			dieTime = CurTime() + CFG.LIFETIME
		})
	end)
end)

local function addFeedText(msg, isStreak)
    table.insert(KillFeed, {type = "meta", msg = msg, isStreak = isStreak,
        spawnTime = CurTime(), dieTime = CurTime() + CFG.LIFETIME})
    if #KillFeed > CFG.MAX_MESSAGES then table.remove(KillFeed, 1) end
end

function CoDHUD_AddKillstreakFeedMessage(msg)
    if GetConVar("gw4x_killstreak_feed"):GetBool() then addFeedText(msg, true) end
end

cvars.AddChangeCallback("gw4x_killstreak_feed", function(_, _, value)
    if tonumber(value) ~= 0 then return end
    for i = #KillFeed, 1, -1 do
        if KillFeed[i].isStreak then table.remove(KillFeed, i) end
    end
end, "GW4X.FlushKillstreakFeed")

function CoDHUD_AddKillfeedMessage(textstr, textstr2, textstr3)
    timer.Simple(0.1, function()
        local msg = language.GetPhrase(textstr)
        local textstr2 = textstr2 and language.GetPhrase(textstr2) or ""
        local textstr3 = textstr3 and language.GetPhrase(textstr3) or ""

        if textstr2 ~= "" or textstr3 ~= "" then
            msg = string.format(msg, textstr2, textstr3)
        end

        addFeedText(msg)
    end)
end

net.Receive("CoDHUD_KillfeedMessage", function()
    local textstr = net.ReadString()
    local textstr2 = net.ReadString() or ""
    local textstr3 = net.ReadString() or ""
	
    CoDHUD_AddKillfeedMessage(textstr, textstr2, textstr3)
end)

-- timer.Create("CoDHUD_DebugKillfeedSpam", 2, 0, function()
    -- if not GetConVar("codhud_enable_killfeed"):GetBool() then return end

    -- local ct = CurTime()

    -- local testMessages = {
        -- "Player1 connected",
        -- "Player2 left the game",
        -- "TestUser joined",
        -- "Bot42 disconnected",
        -- "Debug message lol",
        -- "Something happened"
    -- }

    -- table.insert(KillFeed, {
        -- type = "meta",
        -- msg = table.Random(testMessages),
        -- spawnTime = ct,
        -- dieTime = ct + CFG.LIFETIME
    -- })
-- end)

-- [[ RENDERING ]]
hook.Add("HUDPaint", "CoDHUD_Killfeed_Draw", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden(true) then return end
    if CoDHUD.InReplay then return end
    if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
    if (not GetConVar("codhud_enable_killfeed"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end

	if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].Killfeed then
		CoDHUD[CoDHUD_GetHUDType()].Killfeed(KillFeed, CFG)
	end
end)
