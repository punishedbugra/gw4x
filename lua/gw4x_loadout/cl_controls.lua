-- Local GW4X controls. Engine binds are read, never rewritten by Lua.
GW4X.Controls = GW4X.Controls or {}
local C = GW4X.Controls
C.Rows = {
 movement={
  {"Forward","forward","+forward",IN_FORWARD},{"Move Back","back","+back",IN_BACK},
  {"Move Left","left","+moveleft",IN_MOVELEFT},{"Move Right","right","+moveright",IN_MOVERIGHT},
  {"Stand/Jump","jump","+jump",IN_JUMP},{"Change Stance","duck","+duck",IN_DUCK},
  {"Toggle Prone","prone","iw4_toggleprone"},{"Hold Prone","holdprone","+iw4_prone"},
  {"Sprint/Hold Breath","sprint","+speed",IN_SPEED},{"Walk","walk","+walk",IN_WALK}
 },
 actions={
  {"Fire Weapon","attack","+attack",IN_ATTACK},{"Hold Aim Down the Sight","aim","+attack2",IN_ATTACK2},
  {"Reload","reload","+reload",IN_RELOAD},{"Use","use","+use",IN_USE},
  {"Switch Weapon","nextweapon","invnext"},{"Previous Weapon","prevweapon","invprev"},
  {"Melee","melee","quick_mw2knife"},
  {"Show Objectives/Scores","scores","+showscores"}
 },
 look={{"Look Up","lookup","+lookup"},{"Look Down","lookdown","+lookdown"},{"Center View","centerview","centerview"}},
 chat={{"Text Chat","chat","messagemode"},{"Text Team Chat","teamchat","messagemode2"},{"Voice Chat","voice","+voicerecord"}}
}
local rows, held = {}, {}
for groupName, group in pairs(C.Rows) do
 for _, row in ipairs(group) do
  row.availableDuringCountdown=groupName=="chat" or row[3]=="+showscores"
  row.convar="gw4x_control_"..row[2]
  row.cv=CreateClientConVar(row.convar,"-1",true,row[2]=="melee",row[1],-1,BUTTON_CODE_LAST)
  rows[#rows+1]=row
 end
end
function C.Code(row)
 local code=row.cv:GetInt()
 if code >= 0 then return code end
 local key=input.LookupBinding(row[3],true)
 return key and input.GetKeyCode(key) or 0
end
function C.Set(row,code) RunConsoleCommand(row.convar,tostring(math.Clamp(code,0,BUTTON_CODE_LAST))) end
function C.Reset()
 if GW4X.Killstreaks and GW4X.Killstreaks.Binding then GW4X.Killstreaks.SetBinding(KEY_4)end
 for _,row in ipairs(rows) do RunConsoleCommand(row.convar,"-1") end
 if GW4X.LoadoutActions then
  for _,row in ipairs(GW4X.LoadoutActions.Bindings) do GW4X.LoadoutActions.SetBinding(row.id,row.default) end
 end
end
local function allowed()
 if gui.IsGameUIVisible() or vgui.CursorVisible() or IsValid(vgui.GetKeyboardFocus()) then return false end
 if GW4X.MenuScene and GW4X.MenuScene.IsActive() then return false end
 local ply=LocalPlayer()
 return IsValid(ply) and ply:Alive()
end
local function down(row)
 local code=C.Code(row)
 return code>0 and input.IsButtonDown(code)
end
local function applyBindings(cmd)
 if not allowed() or GW4X.Rules.CountdownLocked() then return end
 local reserved={}
 for _,row in ipairs(rows) do
  local code=row.cv:GetInt()
  if code>0 then reserved[code]=true end
 end
 local managed={}
 for _,row in ipairs(rows) do
  if row[4] then
   local code=row.cv:GetInt()
   local original=input.LookupBinding(row[3],true)
   local originalCode=original and input.GetKeyCode(original)
   if code>=0 or reserved[originalCode] then
    managed[row[2]]=true
    cmd:RemoveKey(row[4])
    if code>0 and down(row) then cmd:SetButtons(bit.bor(cmd:GetButtons(),row[4])) end
   end
  end
 end
 local movement=C.Rows.movement
 local function speed(name,fallback)local cv=GetConVar(name)return cv and cv:GetFloat()or fallback end
 local function effective(row)return not (row.cv:GetInt()<0 and reserved[C.Code(row)]) and down(row) end
 if managed.forward or managed.back then
  cmd:SetForwardMove(((effective(movement[1]) and 1 or 0)-(effective(movement[2]) and 1 or 0))*speed("cl_forwardspeed",10000))
 end
 if managed.left or managed.right then
  cmd:SetSideMove(((effective(movement[4]) and 1 or 0)-(effective(movement[3]) and 1 or 0))*speed("cl_sidespeed",10000))
 end
 local streaks=GW4X.Killstreaks
 if streaks and streaks.RouteSentryPlacement then streaks.RouteSentryPlacement(cmd) end
end
function C.ApplyMove(cmd)
 applyBindings(cmd)
 local streaks=GW4X.Killstreaks
 if streaks and streaks.RouteGunshipInput then return streaks.RouteGunshipInput(cmd) end
end
hook.Add("CreateMove","GW4X.Controls.Keys",function(cmd)
 if IW4 and IW4.Input and IsValid(LocalPlayer()) and IW4.ShouldSimulate(LocalPlayer()) then return end
 C.ApplyMove(cmd)
end)
hook.Add("Think","GW4X.Controls.Commands",function()
 local active=allowed()
 local locked=GW4X.Rules.CountdownLocked()
 for _,row in ipairs(rows) do
  if row[4] then continue end
  local pressed=active and (not locked or row.availableDuringCountdown) and row.cv:GetInt()>=0 and down(row)
  if pressed and not held[row] then
   if (row[3]=="invnext" or row[3]=="invprev") and CoDHUD and CoDHUD.SelectWeaponBind then
    CoDHUD.SelectWeaponBind(row[3])
   else
    RunConsoleCommand(row[3])
   end
  elseif not pressed and held[row] and string.sub(row[3],1,1)=="+" then
   RunConsoleCommand("-"..string.sub(row[3],2))
  end
  held[row]=pressed
 end
end)
function C.IsReserved(code)
 if not allowed() then return end
 for _,row in ipairs(rows) do if code and code>0 and row.cv:GetInt()==code then return true end end
end
hook.Add("PlayerBindPress","GW4X.Controls.Reserve",function(_,_,_,code)
 if C.IsReserved(code) then return true end
end)
