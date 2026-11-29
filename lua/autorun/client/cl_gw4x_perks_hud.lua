GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- GW4X perk spawn popup, preserving the supplied perk addon's timing and motion.
if not CLIENT then return end

GW4X = GW4X or {}
GW4X.Loadouts = GW4X.Loadouts or {}

CreateClientConVar("perks_hud_offset_x", "10", false, false)
CreateClientConVar("perks_hud_offset_y", "250", false, false)

GW4X.CreateFont("PerksHudFont", {
	font = "Conduit ITC",
	size = 30,
	weight = 400,
	antialias = true
})

local HUD_ICON_SIZE = 72
local HUD_ROW_HEIGHT = 80
local TEXT_ICON_GAP = 14
local STAGGER = 0.35
local SLIDE_DURATION = 0.7
local SLIDE_DISTANCE = 150
local HOLD_DURATION = 3.0
local FADE_DURATION = 0.8
local POPUP_NET = "GW4X_Loadout_ShowPerks"
local HUD_POPUP_START
local HUD_POPUP_PERKS = {}
local HUD_POPUP_PRO
local HUD_POPUP_DEATHSTREAK
local iconMaterials = {}

local function findPerkForSlot(slotData,perks)
	if slotData.id=="deathstreak" then return slotData.perks[1] end
	local perkID = perks[slotData.id]
	if perkID == "" then return nil end
	for _, perk in ipairs(slotData.perks or {}) do
		if perk.id == perkID then return perk end
	end
	return nil
end

local function getIcon(path)
	if not iconMaterials[path] then
		iconMaterials[path] = Material(path, "noclamp smooth")
	end
	return iconMaterials[path]
end

function GW4X.Loadouts.DrawPerks(perks,started,permanent,death,proEnabled)
	if not started and not permanent then return end
	local elapsed = permanent and 10 or CurTime()-started
	local perkSlots={}
	for _,slot in ipairs(GW4X.Loadouts.PerkRoster or {}) do perkSlots[#perkSlots+1]=slot end
	for _,entry in ipairs(GW4X.Loadouts.DeathstreakRoster or {}) do
		if entry.id == death then
			table.insert(perkSlots, permanent and #perkSlots + 1 or 1, {id="deathstreak", perks={entry}})
			break
		end
	end
	local slotCount = #perkSlots
	local lastEntryDelay = (slotCount - 1) * STAGGER
	local lastEntryFinish = lastEntryDelay + SLIDE_DURATION
	local holdEnd = lastEntryFinish + HOLD_DURATION
	local totalLifetime = holdEnd + FADE_DURATION
	if not permanent and elapsed > totalLifetime then
		HUD_POPUP_START = nil
		return
	end

	local globalFade = 1
	if not permanent and elapsed > holdEnd then
		local f = (elapsed - holdEnd) / FADE_DURATION
		globalFade = 1 - math.Clamp(f, 0, 1)
	end

	local offsetX = GetConVar("perks_hud_offset_x")
	local offsetY = GetConVar("perks_hud_offset_y")
	local anchorX = ScrW() - (offsetX and offsetX:GetInt() or 10)
	local anchorY = ScrH() - (offsetY and offsetY:GetInt() or 250)

	for index, slotData in ipairs(perkSlots) do
		local perk = findPerkForSlot(slotData,perks)
		if perk then
			local entryDelay = (index - 1) * STAGGER
			local alpha, xOff
			if elapsed < entryDelay then
				alpha = 0
				xOff = SLIDE_DISTANCE
			elseif elapsed < entryDelay + SLIDE_DURATION then
				local frac = math.Clamp((elapsed - entryDelay) / SLIDE_DURATION, 0, 1)
				local eased = 1 - (1 - frac) ^ 2
				alpha = eased
				xOff = SLIDE_DISTANCE * (1 - eased)
			else
				alpha = 1
				xOff = 0
			end

			alpha = alpha * globalFade
			if alpha > 0 then
				local a = math.Clamp(alpha * 255, 0, 255)
				local rowsFromBottom = slotCount - index
				local y = anchorY - rowsFromBottom * HUD_ROW_HEIGHT
				local upgraded
    if permanent then upgraded=istable(proEnabled) and proEnabled[perk.id]
    else upgraded=GW4X.Loadouts.HasUnlockedPro(LocalPlayer(),perk.id) end
				local iconPath = upgraded and perk.proIcon or perk.icon
				local iconMat = getIcon(iconPath)
				if iconMat:IsError() then iconMat=getIcon(perk.icon) end
				local displayName = GW4X.Text(perk.name) .. (upgraded and slotData.id~="deathstreak" and " "..GW4X.Text("Pro") or "")
				local iconSize = HUD_ICON_SIZE
				if slotData.id == "deathstreak" and not permanent then
					local progress = math.Clamp((elapsed - entryDelay) / SLIDE_DURATION, 0, 1)
					iconSize = iconSize * (1 + .17 * math.sin(progress * math.pi))
				end
				local iconX = anchorX - iconSize + xOff
				local iconY = y - iconSize / 2

				surface.SetMaterial(iconMat)
				surface.SetDrawColor(255, 255, 255, a)
				surface.DrawTexturedRect(iconX, iconY, iconSize, iconSize)
				draw.SimpleTextOutlined(displayName, "PerksHudFont", iconX - TEXT_ICON_GAP, y,
					Color(200, 170, 100, a), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER,
					1, Color(0, 0, 0, a))
			end
		end
	end
end
hook.Add("HUDPaint", "GW4X_Loadouts.DrawPerkHudPopup", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
	if GW4X.Killcam and GW4X.Killcam.IsActive() then return end
	if GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen() then return end
	GW4X.Loadouts.DrawPerks(HUD_POPUP_PERKS,HUD_POPUP_START,false,HUD_POPUP_DEATHSTREAK,HUD_POPUP_PRO)
end)

net.Receive(POPUP_NET, function()
	HUD_POPUP_PERKS = {}
	for index = 1, 3 do
		HUD_POPUP_PERKS["perk" .. index] = net.ReadString()
	end
	HUD_POPUP_PRO=net.ReadBool()
	HUD_POPUP_DEATHSTREAK = net.ReadString()
	HUD_POPUP_START = CurTime()
	if CoDHUD_MedalSystem and CoDHUD_MedalSystem.ShowNotice then
		for _, entry in ipairs(GW4X.Loadouts.DeathstreakRoster or {}) do
			if entry.id == HUD_POPUP_DEATHSTREAK then
				CoDHUD_MedalSystem.ShowNotice(GW4X.Text(entry.name), getIcon(entry.icon))
				break
			end
		end
	end
end)
