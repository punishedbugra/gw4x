---- [ CLIENT HITMARKER ] ----

if CLIENT then
    -- [[ VARIABLES ]]
    local hitTime, feedback = 0, 0
    local scoreVal, scoreAlpha, scoreTime, scoreStart = 0, 0, 0, 0
    local scoreScale = 1
    local currentPulseAlpha = 255

    _G.CoDHUD_AddScore = function(amount, hudOnly)
        local ct = CurTime()

		if not hudOnly and CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].LevelData then
			amount = amount * (CoDHUD[CoDHUD_GetHUDType()].LevelData.xpmult or 1)
		end
		
		amount = math.Round(amount)

		if not hudOnly then CoDHUD_AddXP(amount) end
		
        scoreVal   = scoreVal + amount
        scoreAlpha = 255
        scoreTime  = ct + 1.5
        scoreStart = ct
    end

    -- [[ HUD PAINT HOOK ]]
    hook.Add("HUDPaint", "CoDHUD_DrawHitmarkerSystem", function()
     if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden(true) then return end
        if CoDHUD.InReplay then return end
        if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
        local ct = CurTime()
        local cx, cy = ScrW() / 2, ScrH() / 2

        -- DRAW HITMARKER (icon size intentionally fixed, not scaled)
        if ct < hitTime and (GetConVar("codhud_enable_hitmarker"):GetBool() and not GetConVar("codhud_quickdisable_hud"):GetBool()) then
			if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].Hitmarker then
				CoDHUD[CoDHUD_GetHUDType()].Hitmarker(hitTime, feedback)
			end
        end
    end)

    hook.Add("DrawOverlay", "CoDHUD_DrawXPSystem", function()
     if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden(true) then return end
        if CoDHUD.InReplay then return end
        if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
        local ct = CurTime()

        -- SCORE POPUP
        if ct < scoreTime then
            if (GetConVar("codhud_enable_xp"):GetBool() and not GetConVar("codhud_quickdisable_hud"):GetBool()) then
                local animTime = ct - scoreStart

                if animTime < 0.1 then
                    local frac = animTime / 0.2
                    scoreScale        = Lerp(frac, 1, 2.7)
                    currentPulseAlpha = Lerp(frac, 255, 120)
                elseif animTime < 0.3 then
                    local frac = (animTime - 0.2) / 0.2
                    scoreScale        = Lerp(frac, 2.7, 1.0)
                    currentPulseAlpha = Lerp(frac, 120, 255)
                else
                    scoreScale        = 1
                    currentPulseAlpha = 255
                end

                local finalAlpha = scoreAlpha
                if scoreTime - ct < 0.3 then
                    scoreAlpha = math.Approach(scoreAlpha, 0, FrameTime() * 800)
                    finalAlpha = scoreAlpha
                end

				if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].XP then
					CoDHUD[CoDHUD_GetHUDType()].XP(animTime, scoreTime, finalAlpha, scoreScale, currentPulseAlpha, scoreVal)
				end
            end
        else
            scoreVal = 0
        end
    end)

    function CoDHUD.PlayHitmarkerSound(replay)
        if IW4 and IW4.Setting("iw4_hitsounds") and GetConVar("codhud_enable_hitmarker"):GetBool()
            and not GetConVar("codhud_quickdisable_hud"):GetBool() then
            if replay then surface.PlaySound("iw4/mw2/misc/mp_hit_indication_3c.wav")
            else IW4.PlayLocalAlias("mp_hit_alert") end
        end
    end

    net.Receive("CoDHUD_HitNotification", function()
        local isKill = net.ReadBool()
        feedback = net.ReadUInt(2)
        hitTime = IW4 and IW4.ClientSetting("iw4_cl_hitmarker"):GetBool() and CurTime() + 1 or 0
        CoDHUD.PlayHitmarkerSound()

		local killscore = 100
		
		if CoDHUD_ActiveGamemodeCL == "dm" then 
			killscore = 50
		end

        if isKill then _G.CoDHUD_AddScore(killscore) end
    end)
end
