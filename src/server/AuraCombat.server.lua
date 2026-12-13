-- PvP attribution bridge: future server-side abilities call AuraCombatRegister:Fire(attacker, victim).
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local event=Instance.new("RemoteEvent")
event.Name="AuraCombatState"
event.Parent=ReplicatedStorage
local register=Instance.new("BindableEvent")
register.Name="AuraCombatRegister"
register.Parent=game:GetService("ServerScriptService")
local duration=10
local opponents={}
local expiry={}
local function clear(p)
 local old=opponents[p]
 opponents[p]=nil
 expiry[p]=nil
 if p.Parent==Players then event:FireClient(p,nil,0) end
 if old and opponents[old]==p then
  opponents[old]=nil
  expiry[old]=nil
  if old.Parent==Players then event:FireClient(old,nil,0) end
 end
end
local function registerFight(attacker,victim)
 if typeof(attacker)~="Instance" or typeof(victim)~="Instance" then return end
 if not attacker:IsA("Player") or not victim:IsA("Player") or attacker==victim then return end
 if attacker.Parent~=Players or victim.Parent~=Players then return end
 local a=attacker.Character and attacker.Character:FindFirstChildOfClass("Humanoid")
 local b=victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
 if not a or not b or a.Health<=0 or b.Health<=0 then return end
 local deadline=workspace:GetServerTimeNow()+duration
 opponents[attacker]=victim;opponents[victim]=attacker
 expiry[attacker]=deadline;expiry[victim]=deadline
 event:FireClient(attacker,victim,deadline)
 event:FireClient(victim,attacker,deadline)
end
register.Event:Connect(registerFight)
local function watch(p,char)
 local hum=char:WaitForChild("Humanoid",10)
 if not hum then return end
 local previous=hum.Health
 hum.HealthChanged:Connect(function(health)
  if health<previous and health>0 then
   -- Legacy Roblox weapon creator tags are honored only when damage actually occurs.
   local creator=hum:FindFirstChild("creator")
   local attacker=creator and creator:IsA("ObjectValue") and creator.Value
   if attacker and attacker:IsA("Player") then registerFight(attacker,p) end
  end
  previous=health
 end)
 hum.Died:Connect(function() clear(p) end)
end
Players.PlayerAdded:Connect(function(p)
 p.CharacterAdded:Connect(function(char) watch(p,char) end)
 if p.Character then task.spawn(watch,p,p.Character) end
end)
for _,p in ipairs(Players:GetPlayers()) do
 p.CharacterAdded:Connect(function(char) watch(p,char) end)
 if p.Character then task.spawn(watch,p,p.Character) end
end
Players.PlayerRemoving:Connect(clear)
task.spawn(function()
 while true do
  task.wait(.5)
  local t=workspace:GetServerTimeNow()
  for p,deadline in pairs(expiry) do
   if deadline<=t then clear(p) end
  end
 end
end)
