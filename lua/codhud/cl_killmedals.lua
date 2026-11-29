---- [ CLIENT MEDALS ] ----

-- [[ GLOBALS ]]
-- Global flag for the Challenge System to read
_G.CoDHUD_MedalsActive = _G.CoDHUD_MedalsActive or false
_G.CoDHUD_MedalSystem = _G.CoDHUD_MedalSystem or {}

local PRESENT = _G.CoDHUD_Presentation

if CLIENT then
    -- [[ TINKERING MENU ]]
    local medalQueue  = {}
    local activeMedal = nil

    -- [[ HELPERS ]]
	function _G.CoDHUD_MedalSystem.Clear()
		medalQueue = {}
		activeMedal = nil
		PRESENT:Release("medal")
		_G.CoDHUD_MedalsActive = false
	end

	function _G.CoDHUD_MedalSystem.SkipCurrent()
		activeMedal = nil
	end

	function _G.CoDHUD_MedalSystem.GetQueueSize()
		return #medalQueue + (activeMedal and 1 or 0)
	end

	function _G.CoDHUD_MedalSystem.IsBusy()
		return activeMedal ~= nil or #medalQueue > 0
	end

    -- TIMING
	local function GetMedalSpeedMultiplier()
		local count = #medalQueue
		local t = 1.25
		
		if not GetConVar("codhud_enable_medal_faster"):GetBool() then return t end

		if count >= 6 then return t * 0.2 end  -- ultra fast
		if count >= 4 then return t * 0.4 end   -- very fast
		if count >= 3 then return t * 0.6 end   -- faster
		if count >= 2 then return t * 0.8 end  -- slightly faster

		return t -- normal
	end

	-- [[ MEDAL QUEUE LOGIC ]]
	function CoDHUD_MedalSystem.ShowNotice(text, icon, description)
		if not GetConVar("codhud_enable_medals"):GetBool() or GetConVar("codhud_quickdisable_hud"):GetBool() then return end
		medalQueue[#medalQueue + 1] = {text = text, icon = icon, hasIcon = true, desc = description, isSpecial = true}
	end

	net.Receive("CoDHUD_Medal_Stuck", function()
		CoDHUD_MedalSystem.ShowNotice("MW2_SPLASHES_STUCK_SEMTEX", nil, "MW2_SPLASHES_STUCK_SEMTEX_DESC")
	end)

	local function AddMedalToQueue(medalID, hasIcon, pts, isSpecial)
		local duplicate = net.ReadBool()
		if _G.CoDHUD_AddScore and pts>0 then
			_G.CoDHUD_AddScore(pts)
		end
		if duplicate then return end
		if (not GetConVar("codhud_enable_medals"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end

		local hud = CoDHUD[CoDHUD_GetHUDType()]
		local medalsTable = (hud and hud.MedalsTable) or (CoDHUD["mw2"] and CoDHUD["mw2"].MedalsTable)

		if not medalsTable then return end
		local medalData = medalsTable[medalID] or CoDHUD.ExtraMedals and CoDHUD.ExtraMedals[medalID]

		-- Fallback to MW2
		if not medalData and CoDHUD["mw2"] and CoDHUD["mw2"].MedalsTable then
			medalData = CoDHUD["mw2"].MedalsTable[medalID]
		end

		if not medalData then return end

		local txt = medalData[1]
		local desc = medalData[2]
		local tableicon = medalData[3]

		table.insert(medalQueue, {
			id        = medalID,
			text      = txt,
			hasIcon   = hasIcon,
			points    = pts,
			desc      = desc,
			isSpecial = isSpecial
		})
	end

	net.Receive("GW4X_CombatMedal", function()
		local id=net.ReadString()
		local data=CoDHUD.ExtraMedals[id]
		if data then AddMedalToQueue(id,true,data[3],data[3]==0) end
	end)

	-- [[ NETWORK RECEIVERS ]]
	net.Receive("CoDHUD_Medal_Headshot", function()
		AddMedalToQueue("headshot", true, 50)

		if _G.CoDHUD_OnMedalReceived then
			_G.CoDHUD_OnMedalReceived("headshot")
		end
	end)

	net.Receive("CoDHUD_Medal_DoubleKill", function()
		AddMedalToQueue("doublekill", false, 50)
	end)

	net.Receive("CoDHUD_Medal_TripleKill", function()
		AddMedalToQueue("triplekill", false, 100)
	end)

	net.Receive("CoDHUD_Medal_MultiKill", function()
		AddMedalToQueue("multikill", false, 100)
	end)

	net.Receive("CoDHUD_Medal_Longshot", function()
		AddMedalToQueue("longshot", true, 50)

		if _G.CoDHUD_OnMedalReceived then
			_G.CoDHUD_OnMedalReceived("longshot")
		end
	end)

	net.Receive("CoDHUD_Medal_OneShot", function()
		AddMedalToQueue("oneshot", true, 50, true)
	end)

	net.Receive("CoDHUD_Medal_FirstBlood", function()
		AddMedalToQueue("firstblood", true, 100)
	end)

	net.Receive("CoDHUD_Medal_Comeback", function()
		AddMedalToQueue("comeback", true, 100)
	end)

	net.Receive("CoDHUD_Medal_Payback", function()
		AddMedalToQueue("payback", true, 50)

		if _G.CoDHUD_OnMedalReceived then
			_G.CoDHUD_OnMedalReceived("payback")
		end
	end)
	
	-- MEDAL PROGRESS
	hook.Add("Think", "CoDHUD_Medal_Progress", function()
		if not activeMedal then return end

		local speedMul = GetMedalSpeedMultiplier()
		local ct = CurTime()

		-- ONLY track time, DO NOT terminate here anymore
		-- (prevents double-termination conflicts with HUDPaint)
		activeMedal._ct = ct
		activeMedal._speedMul = speedMul
	end)

	-- RENDERING
	hook.Add("HUDPaint", "MW2_DrawMedalsSystem", function()
	 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden(true) then return end
	    if CoDHUD.InReplay then return end
		if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
		local ct = CurTime()
		
		local busy = (activeMedal ~= nil or #medalQueue > 0)
		_G.CoDHUD_MedalsActive = busy

		if not activeMedal and #medalQueue > 0 then
			if PRESENT:Acquire("medal") then

				activeMedal = table.remove(medalQueue, 1)
				activeMedal.start = ct

				local cv_fast_medals = GetConVar("codhud_enable_medal_faster")

				local faster = cv_fast_medals:GetBool()

				if (not faster) or (#medalQueue < 3) then
					if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].MedalsSound then
						surface.PlaySound(CoDHUD[CoDHUD_GetHUDType()].MedalsSound)
					end
				end
			end
		end

		if not activeMedal then return end

		-- TIME HANDLING
		local speedMul = GetMedalSpeedMultiplier()

		if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].Medals then
			local finished = CoDHUD[CoDHUD_GetHUDType()].Medals(speedMul, activeMedal)

			if finished then
				activeMedal = nil
				PRESENT:Release("medal")
			end
		end
	end)
end
