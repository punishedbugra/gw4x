-- Selected equipment lives in slot reserves; its SWEP exists only during use.
-- Quicknade's equip/use/restore lifecycle is implemented here independently.
if SERVER then AddCSLuaFile() end
local LOADOUTS = GW4X.Loadouts
local ACTIONS = GW4X.LoadoutActions or {}
if SERVER and ACTIONS.Shutdown then ACTIONS.Shutdown() end
GW4X.LoadoutActions = ACTIONS
local NET = "GW4X_Loadout_Action"
local PREFIX = "gw4x_equipment_"

function ACTIONS.IsEquipment(weapon)
 return IsValid(weapon) and string.StartWith(weapon:GetClass(), PREFIX)
end

function LOADOUTS.GetEquipmentCount(ply, slot)
 if slot ~= "equipment" and slot ~= "tactical" then return 0 end
 return math.max(ply:GetNW2Int("GW4X_Count_" .. slot, 0), 0)
end

if SERVER then
 util.AddNetworkString(NET)
 util.AddNetworkString("GW4X_EmptyReserve")
 local sessions = {}

 function LOADOUTS.SetEquipmentCount(ply, slot, count)
  if slot ~= "equipment" and slot ~= "tactical" then return end
  ply:SetNW2Int("GW4X_Count_" .. slot, math.Clamp(math.floor(count), 0, 2))
 end

 local function restore(ply, session)
  if not IsValid(ply) or not ply:Alive() then return end
  local current = ply:GetActiveWeapon()
  -- Do not override a deliberate weapon switch or a newly applied class.
  if IsValid(current) and current ~= session.weapon then return end
  local previous = session.previous
  if IsValid(previous) and previous:GetOwner() == ply then
   ply:SelectWeapon(previous:GetClass())
   return
  end
  for _, weapon in ipairs(ply:GetWeapons()) do
   if not ACTIONS.IsEquipment(weapon) then ply:SelectWeapon(weapon:GetClass()) return end
  end
 end

 function ACTIONS.Cancel(ply, shouldRestore)
  local session = sessions[ply]
  if not session then return end
  sessions[ply] = nil
  if not IsValid(ply) then return end
  ply.GW4XEquipmentSession = nil
  if GW4X.Grenades and IsValid(session.primed) then GW4X.Grenades.Drop(ply, session, false) end
  if shouldRestore then restore(ply, session) end
  if IsValid(session.weapon) and session.weapon:GetOwner() == ply then
   ply:StripWeapon(session.class)
  end
 end

 local function equipTemporary(ply, session, count)
  ply.GW4XActionAfter = CurTime() + 0.15
  sessions[ply], ply.GW4XEquipmentSession = session, session
  ply:SetSuppressPickupNotices(true)
  local weapon = ply:Give(session.class)
  ply:SetSuppressPickupNotices(false)
  if not IsValid(weapon) then ACTIONS.Cancel(ply, false) return false end
  session.weapon = weapon
  weapon:SetClip1(count)
  local grenades = GW4X.Grenades
  if not (session.controlUnit or session.sentryCarry) and grenades and not grenades.Start(ply, session) then
   ACTIONS.Cancel(ply, true)
   return false
  end
  -- MG's holster task can outlast the equipment draw or throwback gate.
  if session.controlUnit or session.sentryCarry or weapon.GW4XEquipmentAnimation or weapon.GW4XMineAnimation
   or grenades and grenades.Animated[weapon.EquipmentID] then
   ply:SetActiveWeapon(NULL)
  end
  ply:SelectWeapon(session.class)
  return true
 end

 function ACTIONS.BeginSentryCarry(ply)
  if sessions[ply] then return false end
  return equipTemporary(ply, {
   class="gw4x_equipment_sentry_carry", previous=ply:GetActiveWeapon(), sentryCarry=true
  }, 0)
 end

 function ACTIONS.BeginRadioCall(ply,onClick)
  local now = CurTime()
  if sessions[ply] or not GW4X.Grenades then return false end
  local previous = ply:GetActiveWeapon()
  if ACTIONS.IsEquipment(previous) then return false end
  return equipTemporary(ply, {
   class = "gw4x_equipment_c4", previous = previous, radio = true, detonate = true,
   released = true, readyAt = now + GW4X.Grenades.RadioDrawTime, expiresAt = now + 4, equipUntil = now + .35,
   onClick = onClick
  }, 0)
 end

 function ACTIONS.BeginControlUnit(ply, onReady)
  local grenades=GW4X.Grenades
  local previous=ply:GetActiveWeapon()
  if sessions[ply] or ACTIONS.IsEquipment(previous) or not grenades
   or not LOADOUTS.ControlUnitModel or not util.IsValidModel(LOADOUTS.ControlUnitModel) then
   return false
  end
  local now=CurTime()
  return equipTemporary(ply, {
   class = "gw4x_equipment_control_unit", previous = previous, controlUnit = true,
   onUnitReady = onReady, readyAt = now, equipUntil = now + .65, expiresAt = now + 6
  }, 0)
 end

 function ACTIONS.FinishControlUnit(ply, session, after)
  if not session or sessions[ply] ~= session or not session.controlUnit or session.returnAt then return false end
  if ply:GetActiveWeapon() ~= session.weapon then
   ACTIONS.Cancel(ply, false)
   return false
  end
  local grenades=GW4X.Grenades
  local duration=grenades.PlayControlUnit(session.weapon,grenades.ControlUnitPhase.putaway) or .84
  session.returnAt=CurTime()+math.max(.15,duration)
  session.afterUnit=after
  ply.GW4XActionAfter=session.returnAt+.15
  return true
 end

 local function updateControlUnit(ply,session,now)
  if session.returnAt then
   if now<session.returnAt then return end
   local after=ply:GetActiveWeapon()==session.weapon and session.afterUnit
   ACTIONS.Cancel(ply,true)
   if after then after() end
   return
  end
  if ply:GetActiveWeapon()~=session.weapon then
   if now>=session.equipUntil then ACTIONS.Cancel(ply,true) end
   return
  end
  if session.expiresAt and now>=session.expiresAt then
   ACTIONS.FinishControlUnit(ply,session)
   return
  end
  if session.unitIdle or now<session.readyAt then return end
  local grenades=GW4X.Grenades
  if session.unitDrawn then
   session.unitIdle=true
   grenades.PlayControlUnit(session.weapon,grenades.ControlUnitPhase.idle)
   local ready=session.onUnitReady
   session.onUnitReady=nil
   ready(session)
  else
   local duration=grenades.PlayControlUnit(session.weapon,grenades.ControlUnitPhase.pullout) or 1.4
   session.unitDrawn=true
   session.readyAt=now+math.max(.15,duration)
  end
 end

 function ACTIONS.BeginCareMarker(ply, onThrow, sentry)
  local now = CurTime()
  local previous = ply:GetActiveWeapon()
  if sessions[ply] or not GW4X.Grenades or ACTIONS.IsEquipment(previous) then return false end
  return equipTemporary(ply, {
   class = sentry and "gw4x_equipment_sentry_marker" or "gw4x_equipment_care_marker",
   previous = previous, careMarker = onThrow,
   readyAt = now + .8, expiresAt = now + 30
  }, 1)
 end

 function ACTIONS.Begin(ply, slot, immediate)
  if not IsValid(ply) or not ply:Alive() or ply:InVehicle() or GW4X.Rules.CountdownLocked() then return false end
  if ply:GetNW2Bool("IW4LastStand", false) then return false end
  if IsValid(ply:GetNW2Entity("GW4X_StreakView")) or IsValid(ply:GetNW2Entity("GW4X_ClaimCrate")) then return false end
  if slot ~= "equipment" and slot ~= "tactical" then return false end
  if sessions[ply] or CurTime() < (ply.GW4XActionAfter or 0) then return false end
  local throwback = slot == "equipment" and GW4X.Grenades and GW4X.Grenades.FindThrowback(ply) or nil
  local entry = LOADOUTS.GetEquipmentEntry(slot, throwback and "frag" or ply:GetNW2String("GW4X_Loadout_" .. slot, ""))
  if not entry then return false end
  if entry.id=="blast_shield" then
   -- The screen blacks out for half a second on every use, and the shield can't be toggled again until it clears.
   ply.GW4XActionAfter=CurTime()+.5
   local enabled=not ply:GetNW2Bool("GW4X_BlastShield",false)
   ply:SetNW2Bool("GW4X_BlastShield",enabled)
   ply:SetNW2Float("GW4X_BlastShieldUsed",CurTime())
   ply:EmitSound("gw4x/equipment/mp_item_blast_shield_"..(enabled and "on" or "off")..".wav",65)
   hook.Run("GW4XEquipmentUsed",ply,entry.id)
   return true
  end
  local count = LOADOUTS.GetEquipmentCount(ply, slot)
  local detonate = entry.id == "c4" and count == 0 and LOADOUTS.Mines.HasPlacedC4(ply)
  if count <= 0 and entry.id ~= "blast_shield" and not detonate and not throwback then
   if CurTime() >= (ply.GW4XEmptyNoticeAfter or 0) then
    ply.GW4XEmptyNoticeAfter = CurTime()+0.5
    net.Start("GW4X_EmptyReserve") net.WriteBool(slot == "tactical") net.Send(ply)
   end
   return false
  end
  local previous = ply:GetActiveWeapon()
  if ACTIONS.IsEquipment(previous) then return false end
  local now = CurTime()
  local c4Throw = entry.id == "c4" and not detonate
  local session = {
   slot = slot, class = entry.class, previous = previous,
   readyAt = now + (c4Throw and 0 or throwback and .4 or .8), expiresAt = now + 30,
   equipUntil = c4Throw and now + .35 or nil,
   throwback = throwback,
   released = immediate == true, detonate = detonate
  }
  return equipTemporary(ply, session, count)
 end

 function ACTIONS.Release(ply, slot)
  local session = sessions[ply]
  if session and session.slot == slot then session.released = true end
 end

 function ACTIONS.Shutdown()
  for ply in pairs(sessions) do ACTIONS.Cancel(ply, true) end
 end
 hook.Add("ShutDown", "GW4X.Actions.Cleanup", ACTIONS.Shutdown)

 net.Receive(NET, function(_, ply)
  local action, tactical = net.ReadUInt(2), net.ReadBool()
  local slot = tactical and "tactical" or "equipment"
  if action == 0 then ACTIONS.Begin(ply, slot, false)
  elseif action == 1 then ACTIONS.Release(ply, slot)
  elseif action == 2 then ACTIONS.Begin(ply, slot, true)
  elseif action == 3 then
   local session = sessions[ply]
   if session and not (session.controlUnit or session.sentryCarry) then ACTIONS.Cancel(ply, true) end
  end
 end)

 hook.Add("Think", "GW4X.Actions.UseRestore", function()
  local now = CurTime()
  for ply, session in pairs(sessions) do
   if not IsValid(ply) or not ply:Alive() or not IsValid(session.weapon) then
    ACTIONS.Cancel(ply, false)
   elseif session.sentryCarry then
    if not ply:GetNW2Bool("GW4X_SentryPlacing",false) then ACTIONS.Cancel(ply,true) end
   elseif session.controlUnit then
    updateControlUnit(ply,session,now)
   elseif session.primed and not IsValid(session.primed) then
    ACTIONS.Cancel(ply, true)
   elseif now >= session.expiresAt then
    ACTIONS.Cancel(ply, true)
   elseif session.commitAt and now >= session.commitAt then
    local commit = session.commit
    session.commit, session.commitAt = nil, nil
    if ply:GetActiveWeapon() == session.weapon then
     commit()
     if session.slot and IsValid(session.weapon) then LOADOUTS.SetEquipmentCount(ply, session.slot, session.weapon:Clip1()) end
    else
     ACTIONS.Cancel(ply, false)
    end
   elseif session.returnAt and now >= session.returnAt then
    ACTIONS.Cancel(ply, true)
   elseif not session.returnAt and session.released and now >= session.readyAt then
    if ply:GetActiveWeapon() ~= session.weapon then
     if not session.equipUntil or now >= session.equipUntil then ACTIONS.Cancel(ply, false) end
    elseif session.radio then
     GW4X.Grenades.ReleaseAnimation(session.weapon, "putaway")
     session.returnAt = now + GW4X.Grenades.C4PutawayTime
     if session.onClick then
      session.commitAt = now + .10
      session.commit = function() session.onClick(session) end
     end
     ply.GW4XActionAfter = session.returnAt + .15
    elseif session.careMarker then
     local grenades=GW4X.Grenades
     if not grenades.PrimeMarker(ply,session,now) then
      grenades.Throw(ply,session)
      session.returnAt=now+(session.returnDelay or .5)
      ply.GW4XActionAfter=session.returnAt+.15
     end
    else
     session.firing = true
     if session.detonate then session.weapon:SecondaryAttack() else session.weapon:PrimaryAttack() end
     session.firing = false
     if not session.throwback then LOADOUTS.SetEquipmentCount(ply, session.slot, session.weapon:Clip1()) end
     session.returnAt = now + (session.returnDelay or 0.5)
     ply.GW4XActionAfter = session.returnAt + 0.15
    end
   end
  end
 end)

 hook.Add("PlayerSwitchWeapon", "GW4X.Actions.TemporaryOnly", function(ply, old, new)
  local session = sessions[ply]
  if ACTIONS.IsEquipment(new) and (not session or new:GetClass() ~= session.class) then return true end
  if session and old == session.weapon and new ~= session.weapon then
   if session.sentryCarry then return true end
   -- Defer stripping until the engine has finished the switch.
   timer.Simple(0, function()
    if sessions[ply] == session then ACTIONS.Cancel(ply, false) end
   end)
  end
 end)
 hook.Add("PlayerDeath", "GW4X.Actions.Death", function(ply) ACTIONS.Cancel(ply, false) end)
 hook.Add("PlayerDisconnected", "GW4X.Actions.Disconnect", function(ply) ACTIONS.Cancel(ply, false) end)
 hook.Add("PlayerSpawn", "GW4X.Actions.Spawn", function(ply) ACTIONS.Cancel(ply, false) end)
 hook.Add("PlayerDroppedWeapon", "GW4X.Actions.NoEquipmentDrops", function(ply, weapon)
  if ACTIONS.IsEquipment(weapon) then
   ACTIONS.Cancel(ply, false)
   if IsValid(weapon) then weapon:Remove() end
  end
 end)
 return
end

ACTIONS.Bindings = {
 { id = "tactical", label = "Special Grenade", convar = "gw4x_bind_tactical", default = KEY_Q },
 { id = "equipment", label = "Equipment", convar = "gw4x_bind_equipment", default = KEY_G },
 { id = "equipment_alt", label = "Equipment (Alternate)", convar = "gw4x_bind_equipment_alt", default = MOUSE_MIDDLE }
}
for _, binding in ipairs(ACTIONS.Bindings) do
 binding.cvar = CreateClientConVar(binding.convar, tostring(binding.default), true, false, binding.label, 0, BUTTON_CODE_LAST)
end

function ACTIONS.SetBinding(id, code)
 code = math.floor(tonumber(code) or 0)
 if code < 0 or code > BUTTON_CODE_LAST then return false end
 for _, binding in ipairs(ACTIONS.Bindings) do
  if binding.id == id then RunConsoleCommand(binding.convar, tostring(code)) return true end
 end
 return false
end

function ACTIONS.GetBindingLabel(id)
 for _, binding in ipairs(ACTIONS.Bindings) do
  if binding.id == id then
   local code = binding.cvar:GetInt()
   local mouse={[MOUSE_LEFT]="Left Mouse",[MOUSE_RIGHT]="Right Mouse",[MOUSE_MIDDLE]="Middle Mouse"}
   return code>0 and(mouse[code]and GW4X.Text(mouse[code])or string.upper(language.GetPhrase(input.GetKeyName(code)or "")))or GW4X.Text("Unbound")
  end
 end
 return "UNBOUND"
end

local function canUse()
 local ply = LocalPlayer()
 if not IsValid(ply) or not ply:Alive() or ply:InVehicle() or GW4X.Rules.CountdownLocked() then return false end
 if ply:GetNW2Bool("IW4LastStand", false) then return false end
 if IsValid(ply:GetNW2Entity("GW4X_StreakView")) or IsValid(ply:GetNW2Entity("GW4X_ClaimCrate")) then return false end
 if gui.IsGameUIVisible() or vgui.CursorVisible() or IsValid(vgui.GetKeyboardFocus()) then return false end
 if GW4X.MenuScene and GW4X.MenuScene.IsActive() then return false end
 if GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen() then return false end
 if GW4X.LoadoutMenu and GW4X.LoadoutMenu.IsOpen() then return false end
 return true
end
ACTIONS.CanUse = canUse

local function send(action, slot)
 net.Start(NET)
 net.WriteUInt(action, 2)
 net.WriteBool(slot == "tactical")
 net.SendToServer()
end
local held = { equipment = false, tactical = false }
local engaged = {}
local commandHeld = {}
hook.Add("Think", "GW4X.Actions.Keys", function()
 local down = { equipment = commandHeld.equipment == true, tactical = commandHeld.tactical == true }
 for _, binding in ipairs(ACTIONS.Bindings) do
  local code = binding.cvar:GetInt()
  if code > 0 and code <= BUTTON_CODE_LAST and input.IsButtonDown(code) then
   down[binding.id == "tactical" and "tactical" or "equipment"] = true
  end
 end
 for _, slot in ipairs({ "tactical", "equipment" }) do
  local allowed = canUse()
  if not allowed and engaged[slot] then send(3, slot) engaged[slot] = nil commandHeld[slot] = nil
  elseif allowed and down[slot] and not held[slot] then send(0, slot) engaged[slot] = true
  elseif not down[slot] and engaged[slot] then send(1, slot) engaged[slot] = nil end
  held[slot] = down[slot]
 end
end)

hook.Add("PlayerBindPress", "GW4X.Actions.ReserveKeys", function(_, _, _, code)
 for _, binding in ipairs(ACTIONS.Bindings) do
  local slot=binding.id=="tactical" and "tactical" or "equipment"
  if code and code > 0 and code == binding.cvar:GetInt() and canUse() then return true end
 end
end)

for _, slot in ipairs({ "equipment", "tactical" }) do
 local actionSlot = slot
 concommand.Add("gw4x_use_" .. slot, function() if canUse() then send(2, actionSlot) end end)
 concommand.Add("+gw4x_" .. slot, function()
  if canUse() then send(0, actionSlot) engaged[actionSlot] = true commandHeld[actionSlot] = true held[actionSlot] = true end
 end)
 concommand.Add("-gw4x_" .. slot, function()
  send(1, actionSlot) engaged[actionSlot] = nil commandHeld[actionSlot] = nil held[actionSlot] = false
 end)
end
