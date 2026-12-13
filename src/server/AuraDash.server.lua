-- Directional Aura Dash: server validates direction, energy, cooldown and swept collisions.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local remote=Instance.new("RemoteFunction");remote.Name="AuraDash";remote.Parent=RS
local fx=Instance.new("RemoteEvent");fx.Name="AuraDashVisual";fx.Parent=RS
local DURATION=.65
local COOLDOWN=3
local COST=5
local last={}
local busy={}
local airUsed={}
local function grounded(hum)
 return hum.FloorMaterial~=Enum.Material.Air
end
local function allowedDistance(char,root,dir,maxDistance,margin)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 params.FilterDescendantsInstances={char}
 params.IgnoreWater=false
 local hit=workspace:Blockcast(CFrame.new(root.Position),Vector3.new(2.8,4,2.8),dir*maxDistance,params)
 return math.max(0,math.min(maxDistance,hit and hit.Distance-(margin or 0) or maxDistance))
end
local function normalizeDirection(value,root,hum)
 if typeof(value)~="Vector3" or value.X~=value.X or value.Y~=value.Y or value.Z~=value.Z or value.Magnitude<.5 or value.Magnitude>1.5 then return nil end
 local dir=value.Unit
 if dir.Y<-.35 and grounded(hum) then return nil end
 -- Only straight vertical or horizontal directions; no steep diagonal exploit.
 if math.abs(dir.Y)>.35 and math.abs(dir.Y)<.85 then return nil end
 if math.abs(dir.Y)>=.85 then
  dir=Vector3.new(0,dir.Y>0 and 1 or -1,0)
 else
  dir=Vector3.new(dir.X,0,dir.Z).Unit
 end
 return dir
end
remote.OnServerInvoke=function(p,requested)
 if busy[p] or p:GetAttribute("Meditating") then return false end
 local char=p.Character
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 local root=char and char:FindFirstChild("HumanoidRootPart")
 if not hum or not root or hum.Health<=0 or root.Anchored then return false end
 local dir=normalizeDirection(requested,root,hum)
 if not dir then return false end
 local now=workspace:GetServerTimeNow()
 local onGround=grounded(hum)
 if onGround then airUsed[p]=0 end
 if not onGround and (airUsed[p] or 0)>=1 then return false end
 if now-(last[p] or -100)<COOLDOWN then return false end
 local energy=p:GetAttribute("Energy") or 0
 if energy<COST then return false end
 local look=root.CFrame.LookVector
 local forward=Vector3.new(look.X,0,look.Z)
 if forward.Magnitude<.01 then forward=Vector3.new(0,0,-1) else forward=forward.Unit end
 local horizontal=Vector3.new(dir.X,0,dir.Z)
 local distance
 if dir.Y>.5 then distance=25
 elseif dir.Y<-.5 then distance=35
 elseif horizontal:Dot(forward)>.8 then distance=45
 else distance=30 end
 local available=allowedDistance(char,root,dir,distance,.6)
 if available<3 then return false end
 last[p]=now;busy[p]=true
 if not onGround then airUsed[p]=(airUsed[p] or 0)+1 end
 p:SetAttribute("Energy",energy-COST)
 p:SetAttribute("DashUntil",now+DURATION)
 fx:FireClient(p,DURATION,dir)
 local original=hum.AutoRotate
 hum.AutoRotate=false
 local horizontalDir=Vector3.new(dir.X,0,dir.Z)
 local desiredFacing=horizontalDir.Magnitude>.5 and CFrame.lookAt(Vector3.zero,horizontalDir.Unit) or nil
 local TURN_TIME=.18
 local elapsed=0
 local traveled=0
 local connection
 local function stop()
  if connection then connection:Disconnect();connection=nil end
  busy[p]=nil
  if hum.Parent then hum.AutoRotate=original end
  if p.Parent==Players then p:SetAttribute("DashUntil",0) end
 end
 connection=RunService.Heartbeat:Connect(function(dt)
  if p.Character~=char or hum.Health<=0 or not root.Parent then stop();return end
  elapsed=math.min(DURATION,elapsed+dt)
  local progress=elapsed/DURATION
  -- Face the travel direction during the run, without delaying translation.
  if desiredFacing then
   local turnAlpha=math.min(1,dt/TURN_TIME*2)
   local currentRotation=root.CFrame-root.Position
   local targetRotation=desiredFacing
   local rotated=currentRotation:Lerp(targetRotation,turnAlpha)
   root.CFrame=CFrame.new(root.Position)*rotated
  end
  local eased=progress*progress*(3-2*progress)
  local target=available*eased
  local step=math.max(0,target-traveled)
  local safe=allowedDistance(char,root,dir,math.max(step,.01),0)
  step=math.min(step,safe)
  if step>.001 then
   root.CFrame=root.CFrame+dir*step
   traveled+=step
  end
  root.AssemblyLinearVelocity=Vector3.zero
  if elapsed>=DURATION or (step<.001 and target-traveled>.05) then stop() end
 end)
 return true
end
Players.PlayerAdded:Connect(function(p)
 p.CharacterAdded:Connect(function()
  airUsed[p]=0;busy[p]=nil
 end)
end)
Players.PlayerRemoving:Connect(function(p)
 last[p]=nil;busy[p]=nil;airUsed[p]=nil
end)
