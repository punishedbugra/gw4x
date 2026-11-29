---- [ CLIENT MINIMAP ] ----
CoDHUD_DeathCache = CoDHUD_DeathCache or {}
CoDHUD_VisCache = CoDHUD_VisCache or {}

function CoDHUD_GetRadar()
    local map = GW4X and GW4X.TacticalMap
    if not map then return end
    if not CoDHUD._radar or CoDHUD._radar.GW4XNative ~= true then
        CoDHUD._radar = map.CreateRadar()
        CoDHUD._radar.GW4XNative = true
    end
    return CoDHUD._radar
end

hook.Add("HUDPaint", "MW2_Minimap_UAV", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    if CoDHUD.InReplay then return end
    if GW4X.Rules and GW4X.Rules.HideHUD() then return end
    if GW4X and GW4X.TacticalMap and GW4X.TacticalMap.IsCapturing() then return end
    if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end
    
    if (not GetConVar("codhud_enable_minimap"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end
	if not GetConVar("cl_drawhud"):GetBool() then return end


	local radar = CoDHUD_GetRadar()

	if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].Minimap then
		CoDHUD[CoDHUD_GetHUDType()].Minimap(ply, radar)
	end
end)
