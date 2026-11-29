local hidden = {}
for name in string.gmatch([[
 CHudAmmo CHudBattery CHudChat CHudCloseCaption CHudCrosshair CHudDamageIndicator
 CHudDeathNotice CHudGeiger CHudHealth CHudHintDisplay CHudHistoryResource CHudItemPickup
 CHudMenu CHudMessage CHudPoisonDamageIndicator CHudSecondaryAmmo CHudSecondaryWeaponAmmo
 CHudSquadStatus CHudSuitPower CHudTargetID CHudTrain CHudVehicle CHudVehicleHealth
 CHudWeapon CHudWeaponSelection CHudZoom CHUDQuickInfo
]], "%S+") do hidden[name] = true end

hook.Add("HUDShouldDraw", "GW4X.StockHUD.Hide", function(name)
 if hidden[name] then return false end
end)
for _, name in ipairs({"HUDWeaponPickedUp", "HUDItemPickedUp", "HUDAmmoPickedUp",
 "HUDDrawPickupHistory", "HUDDrawTargetID"}) do
 hook.Add(name, "GW4X.StockHUD.Hide", function() return false end)
end
hook.Add("DrawDeathNotice", "GW4X.StockHUD.Hide", function() return true end)

local currentWeapon, lastWeapon
hook.Add("Think", "GW4X.StockHUD.LastWeapon", function()
 local ply = LocalPlayer()
 if not IsValid(ply) or not ply:Alive() then currentWeapon,lastWeapon=nil,nil return end
 local weapon = ply:GetActiveWeapon()
 if IsValid(weapon) and weapon ~= currentWeapon then
  lastWeapon, currentWeapon = currentWeapon, weapon
 end
end)

-- Source skips its slot and wheel binds when CHudWeaponSelection is hidden.
local function selectWeapon(ply, bind, code)
 if not IsValid(ply) or not ply:Alive() or CoDHUD.InReplay or CoDHUD_ScoreboardOpened then return end
 local menu = GW4X and GW4X.CODPauseMenu
 if menu and menu.IsOpen and menu.IsOpen() then return end
 if gui.IsGameUIVisible() or vgui.CursorVisible() then return end
 local streaks = GW4X and GW4X.Killstreaks
 if (bind=="slot1" or bind=="slot2") and streaks and streaks.ActiveGunship and IsValid(streaks.ActiveGunship()) then return true end
 local streakKey = streaks and streaks.Binding and streaks.Binding:GetInt()
 if streakKey and streakKey > 0 and (code == streakKey or input.IsButtonDown(streakKey)) then return end
 local slot = tonumber(bind:match("^slot(%d+)$"))
 local step = bind == "invnext" and 1 or bind == "invprev" and -1
 if not slot and not step and bind ~= "lastinv" then return end
 if GW4X.Rules.CountdownLocked() then return true end
 local active = ply:GetActiveWeapon()
 if GW4X.LoadoutActions and GW4X.LoadoutActions.IsEquipment(active) then return true end
 local target
 if bind == "lastinv" then
  target = lastWeapon
 else
  local ordered = {}
  for _, weapon in ipairs(ply:GetWeapons()) do
   if not slot or weapon:GetSlot() == slot - 1 then ordered[#ordered + 1] = weapon end
  end
  table.sort(ordered, function(a, b)
   if a:GetSlot() ~= b:GetSlot() then return a:GetSlot() < b:GetSlot() end
   if a:GetSlotPos() ~= b:GetSlotPos() then return a:GetSlotPos() < b:GetSlotPos() end
   return a:EntIndex() < b:EntIndex()
  end)
  if #ordered > 0 then
   local current = table.KeyFromValue(ordered, active) or (step == -1 and 1 or 0)
   target = ordered[(current - 1 + (step or 1)) % #ordered + 1]
  end
 end
 if IsValid(target) and target ~= active and target:GetOwner() == ply then input.SelectWeapon(target) end
 return true
end

function CoDHUD.SelectWeaponBind(bind)
 return selectWeapon(LocalPlayer(), bind)
end
hook.Add("PlayerBindPress", "GW4X.StockHUD.WeaponBinds", function(ply, bind, pressed, code)
 if not pressed then return end
 local controls = GW4X and GW4X.Controls
 if controls and controls.IsReserved and controls.IsReserved(code) then return end
 return selectWeapon(ply, bind, code)
end)
