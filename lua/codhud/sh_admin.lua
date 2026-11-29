---- [ SHARED CONVARS & FRIENDLY FIRE ] ----

CreateConVar("codhud_score_limit", "75", {FCVAR_REPLICATED, FCVAR_ARCHIVE, FCVAR_NOTIFY}, "Sets the score limit for the HUD, measured in kills.")
CreateConVar("codhud_time_limit", "10", {FCVAR_REPLICATED, FCVAR_ARCHIVE, FCVAR_NOTIFY}, "Sets the match time limit, measured in minutes.")
CreateConVar("codhud_matchstart_timer", "16", {FCVAR_REPLICATED, FCVAR_ARCHIVE, FCVAR_NOTIFY}, "Sets the match start timer.")
CreateConVar("codhud_friendly_fire", "0", {FCVAR_REPLICATED, FCVAR_ARCHIVE, FCVAR_NOTIFY}, "If 0, players on the same faction cannot damage each other.")

if SERVER then
    hook.Add("PlayerShouldTakeDamage", "CoDHUD_FactionFriendlyFire", function(victim, attacker)
		if CoDHUD_ActiveGamemode == "dm" then return end
		
        if GetConVar("codhud_friendly_fire"):GetBool() then return end
        if not IsValid(attacker) or not attacker:IsPlayer() then return end
        if victim == attacker then return end

        if victim:GetNW2String("CoDHUD_Faction", "rangers") == attacker:GetNW2String("CoDHUD_Faction", "rangers") then
            return false
        end
    end)
end

if SERVER then
    util.AddNetworkString("CoDHUD_SetConVar")

    local editableConVars = {
        codhud_enable_roundend = true,
        codhud_friendly_fire = true,
        codhud_score_limit = true,
        codhud_time_limit = true,
        codhud_matchstart_timer = true,
        codhud_autobalance_on_roundstart = true,
        codhud_restrictfactions = true,
        codhud_selected_gamemode = true,
        codhud_autofaction_limit = true,
        gw4x_final_killcam_enable = true,
        gw4x_factionmodels_enable = true,
        gw4x_battlechatter_server = true,
        gw4x_mw2_audio = true
    }

    net.Receive("CoDHUD_SetConVar", function(_, ply)
        if not IsValid(ply) or not ply:IsAdmin() then return end

        local cvar = net.ReadString()
        local value = net.ReadString()

        local rule=cvar:match("^gw4x_rule_(.+)$")
        local setting=rule and GW4X.Rules and GW4X.Rules.Settings[rule]
        if cvar == CoDHUD.Factions.SelectionConVar then
            local mask = tonumber(value)
            if not mask or mask < 0 or mask > CoDHUD.Factions.SelectionMax or mask ~= math.floor(mask) then return end
            GetConVar(cvar):SetInt(mask)
            return
        elseif setting then
            local valid=false
            for _,choice in ipairs(setting[2]) do if tonumber(value)==choice[2] then valid=true end end
            if not valid then return end
        elseif not editableConVars[cvar] and cvar~="gw4x_killcam_enable" then return end

        local cv = GetConVar(cvar)
        if not cv then return end

		-- local valtext = cv:GetBool() and "CoDHUD.System.Disabled" or "CoDHUD.System.Enabled"

		net.Start("CoDHUD_KillfeedMessage")
			net.WriteString("CoDHUD.System.CVChanged")
			net.WriteString(cvar)
			net.WriteString(value)
		net.Broadcast()
		
        RunConsoleCommand(cvar, value)
    end)
end

function CoDHUD_SetServerConVar(cvar, value)
    net.Start("CoDHUD_SetConVar")
        net.WriteString(cvar)
        net.WriteString(tostring(value))
    net.SendToServer()
end
