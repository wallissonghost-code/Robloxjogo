-- Server-authoritative Aura Dash. Destination is rechecked server-side.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local remote=Instance.new("RemoteFunction")
remote.Name="AuraDash";remote.Parent=RS
local fx=Instance.new("RemoteEvent")
fx.Name="AuraDashVisual";fx.Parent=RS
local DISTANCE=45
local DURATION=.5
local COOLDOWN=3
local COST=5
local last={}
local busy={}
local function direction(root)
 local v=root.CFrame.LookVector
 local flat=Vector3.new(v.X,0,v.Z)
 return flat.Magnitude>.01 and flat.Unit or Vector3.new(0,0,-1)
end
local function distanceAllowed(char,root,dir)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 params.FilterDescendantsInstances={char}
 params.IgnoreWater=false
 local hit=workspace:Blockcast(CFrame.new(root.Position),Vector3.new(3,4,3),dir*DISTANCE,params)
 return math.max(0,math.min(DISTANCE,hit and hit.Distance-1 or DISTANCE))
end
remote.OnServerInvoke=function(p)
 if busy[p] or p:GetAttribute("Meditating") then return false end
 local char=p.Character
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 local root=char and char:FindFirstChild("HumanoidRootPart")
 if not hum or not root or hum.Health<=0 or root.Anchored then return false end
 local now=workspace:GetServerTimeNow()
 if now-(last[p] or -100)<COOLDOWN then return false end
 local energy=p:GetAttribute("Energy") or 0
 if energy<COST then return false end
 local dir=direction(root)
 local distance=distanceAllowed(char,root,dir)
 if distance<3 then return false end
 last[p]=now;busy[p]=true
 p:SetAttribute("Energy",energy-COST)
 p:SetAttribute("DashUntil",now+DURATION)
 fx:FireClient(p,DURATION)
 local original=hum.AutoRotate
 hum.AutoRotate=false
 local start=root.Position
 local elapsed=0
 local connection
 connection=RunService.Heartbeat:Connect(function(dt)
  if p.Character~=char or hum.Health<=0 or not root.Parent then
   connection:Disconnect();busy[p]=nil;hum.AutoRotate=original;p:SetAttribute("DashUntil",0);return
  end
  elapsed=math.min(DURATION,elapsed+dt)
  local progress=elapsed/DURATION
  local eased=progress*progress*(3-2*progress)
  local desired=distance*eased
  local remaining=distanceAllowed(char,root,dir)
  local step=math.min(math.max(0,desired-(root.Position-start):Dot(dir)),remaining)
  if step>0 then
   root.CFrame=root.CFrame+dir*step
  end
  root.AssemblyLinearVelocity=Vector3.new(0,root.AssemblyLinearVelocity.Y,0)
  if elapsed>=DURATION or remaining<.15 then
   connection:Disconnect();busy[p]=nil;hum.AutoRotate=original;p:SetAttribute("DashUntil",0)
  end
 end)
 return true
end
Players.PlayerRemoving:Connect(function(p) last[p]=nil;busy[p]=nil end)
