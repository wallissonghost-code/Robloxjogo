-- Directional Aura Dash: touch joystick aiming and keyboard Q + movement modifiers.
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("AuraDash")
local dashVisual=RS:WaitForChild("AuraDashVisual")
local visualUntil=0
local visualDirection=Vector3.new(0,0,-1)
dashVisual.OnClientEvent:Connect(function(duration,dir)
 visualUntil=os.clock()+duration
 if typeof(dir)=="Vector3" then visualDirection=dir end
end)
local COOLDOWN=3
local nextReady=0
local holding=false
local pending=false
local drag=Vector2.zero
local touchInput=nil
local activeTouchId=nil
local preview=Instance.new("Folder")
preview.Name="LocalDashTrajectory";preview.Parent=workspace.CurrentCamera
local dots={}
for i=1,15 do
 local part=Instance.new("Part")
 part.Name="DashDot";part.Anchored=true;part.CanCollide=false
 part.CanTouch=false;part.CanQuery=false;part.CastShadow=false
 part.Material=Enum.Material.Neon;part.Color=Color3.fromRGB(90,198,255)
 part.Size=Vector3.new(.32,.12,.9);part.Transparency=1;part.Parent=preview
 dots[i]=part
end
local endpoint=Instance.new("Part")
endpoint.Name="DashEndpoint";endpoint.Shape=Enum.PartType.Ball
endpoint.Anchored=true;endpoint.CanCollide=false;endpoint.CanTouch=false;endpoint.CanQuery=false
endpoint.Material=Enum.Material.Neon;endpoint.Color=Color3.fromRGB(155,229,255)
endpoint.Size=Vector3.new(.85,.85,.85);endpoint.Transparency=1;endpoint.Parent=preview
local screen=Instance.new("ScreenGui")
screen.Name="AuraDashControls";screen.ResetOnSpawn=false
screen.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets;screen.Parent=player:WaitForChild("PlayerGui")
local button=Instance.new("TextButton")
button.Name="DirectionalDash360";button.AnchorPoint=Vector2.new(1,1)
button.Position=UDim2.new(1,-24,1,-142);button.Size=UDim2.fromOffset(94,94)
button.BackgroundColor3=Color3.fromRGB(17,43,66);button.BackgroundTransparency=.12
button.BorderSizePixel=0;button.Text="";button.Visible=UIS.TouchEnabled;button.Parent=screen
local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(1,0);corner.Parent=button
local outline=Instance.new("UIStroke");outline.Color=Color3.fromRGB(79,179,241);outline.Thickness=1.5;outline.Parent=button
local knob=Instance.new("Frame")
knob.AnchorPoint=Vector2.new(.5,.5);knob.Position=UDim2.fromScale(.5,.5)
knob.Size=UDim2.fromOffset(43,43);knob.BackgroundColor3=Color3.fromRGB(35,107,163)
knob.BorderSizePixel=0;knob.Parent=button
local kc=Instance.new("UICorner");kc.CornerRadius=UDim.new(1,0);kc.Parent=knob
local dashText=Instance.new("TextLabel")
dashText.BackgroundTransparency=1;dashText.Size=UDim2.fromScale(1,1)
dashText.Text="360°";dashText.Font=Enum.Font.GothamBold;dashText.TextSize=11
dashText.TextColor3=Color3.fromRGB(235,249,255);dashText.Parent=knob
local cooldownLabel=Instance.new("TextLabel")
cooldownLabel.BackgroundTransparency=1;cooldownLabel.Size=UDim2.fromScale(1,1)
cooldownLabel.Font=Enum.Font.GothamBold;cooldownLabel.TextSize=15
cooldownLabel.TextColor3=Color3.new(1,1,1);cooldownLabel.Text="";cooldownLabel.Parent=button
local function eligible()
 local char=player.Character
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 return hum and hum.Health>0 and not player:GetAttribute("Meditating")
 and (player:GetAttribute("Energy") or 0)>=5
 and workspace:GetServerTimeNow()>=nextReady and not pending
end
local function forwardRight()
 local char=player.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 if not root then return nil end
 local v=root.CFrame.LookVector
 local forward=Vector3.new(v.X,0,v.Z)
 if forward.Magnitude<.01 then return nil end
 forward=forward.Unit
 return forward,Vector3.new(-forward.Z,0,forward.X)
end
local function selectedDirection()
 local forward,right=forwardRight()
 if not forward then return nil end
 local hum=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
 if UIS.KeyboardEnabled and not UIS.TouchEnabled then
  if UIS:IsKeyDown(Enum.KeyCode.Space) then return Vector3.yAxis end
  if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl) then
   return hum and hum.FloorMaterial==Enum.Material.Air and -Vector3.yAxis or forward
  end
  local x=(UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0)-(UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
  local z=(UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0)-(UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
  local move=right*x+forward*z
  return move.Magnitude>.1 and move.Unit or forward
 end
 if drag.Magnitude<.2 then return forward end
 local x,y=drag.X,drag.Y
 if math.abs(y)>.72 and math.abs(y)>math.abs(x)*1.3 then
  if y<0 then return Vector3.yAxis end
  if hum and hum.FloorMaterial==Enum.Material.Air then return -Vector3.yAxis end
  return -forward
 end
 local move=right*x+forward*(-y)
 return move.Magnitude>.1 and move.Unit or forward
end
local function rangeFor(dir,forward)
 if dir.Y>.5 then return 25 end
 if dir.Y<-.5 then return 35 end
 return dir:Dot(forward)>.8 and 45 or 30
end
local function aim()
 local char=player.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 local dir=selectedDirection()
 local forward=forwardRight()
 if not root or not dir or not forward then return nil end
 local dist=rangeFor(dir,forward)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 params.FilterDescendantsInstances={char,preview}
 local hit=workspace:Blockcast(CFrame.new(root.Position),Vector3.new(2.8,4,2.8),dir*dist,params)
 dist=math.max(0,math.min(dist,hit and hit.Distance-.6 or dist))
 return root.Position,dir,dist
end
local function hide()
 for _,dot in ipairs(dots) do dot.Transparency=1 end
 endpoint.Transparency=1
end
local function execute()
 if not eligible() then return end
 local dir=selectedDirection()
 if not dir then return end
 pending=true
 nextReady=workspace:GetServerTimeNow()+COOLDOWN
 hide()
 task.spawn(function()
  local ok,success=pcall(function() return remote:InvokeServer(dir) end)
  if not ok or not success then
   warn("[AuraDash] Server rejected dash:",success)
   nextReady=workspace:GetServerTimeNow()
  end
  pending=false
 end)
end
local function start()
 if eligible() then holding=true end
end
local function finish()
 if holding then holding=false;execute() end
 drag=Vector2.zero
 knob.Position=UDim2.fromScale(.5,.5)
end
local function updateDrag(position)
 local center=button.AbsolutePosition+button.AbsoluteSize*.5
 local offset=Vector2.new(position.X-center.X,position.Y-center.Y)
 drag=offset/40
 if drag.Magnitude>1 then drag=drag.Unit end
 knob.Position=UDim2.new(.5,drag.X*22,.5,drag.Y*22)
end
button.InputBegan:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.Touch then
  if not touchInput and eligible() then touchInput=input;activeTouchId=input;start();updateDrag(input.Position) end
 elseif input.UserInputType==Enum.UserInputType.MouseButton1 then start() end
end)
UIS.InputChanged:Connect(function(input)
 if holding and touchInput and input.UserInputType==Enum.UserInputType.Touch then
  if input==touchInput then updateDrag(input.Position) end
 end
end)
UIS.InputEnded:Connect(function(input)
 if touchInput==input then finish();touchInput=nil;activeTouchId=nil
 elseif input.UserInputType==Enum.UserInputType.MouseButton1 and holding then finish()
 elseif input.KeyCode==Enum.KeyCode.Q then finish() end
end)
UIS.InputBegan:Connect(function(input,processed)
 if not processed and input.KeyCode==Enum.KeyCode.Q then start() end
end)
RunService.RenderStepped:Connect(function()
 local remain=math.max(0,nextReady-workspace:GetServerTimeNow())
 cooldownLabel.Text=remain>.05 and string.format("%.1f",remain) or ""
 button.BackgroundColor3=remain>.05 and Color3.fromRGB(38,48,61) or Color3.fromRGB(17,43,66)
 if not holding or not eligible() then hide();return end
 local origin,dir,dist=aim()
 if not origin then hide();return end
 for i,dot in ipairs(dots) do
  local d=i*3
  dot.Transparency=d<=dist and .18 or 1
  if d<=dist then
   local position=origin+dir*d-Vector3.new(0,2.1,0)
   dot.CFrame=CFrame.lookAt(position,position+dir)
  end
 end
 endpoint.Transparency=dist>=3 and .1 or 1
 if dist>=3 then endpoint.Position=origin+dir*dist-Vector3.new(0,2.1,0) end
end)
player.CharacterAdded:Connect(function() holding=false;touchInput=nil;activeTouchId=nil;drag=Vector2.zero;hide() end)

-- Procedural high-speed sprint while dashing (R6 and R15); restores default Animate afterwards.
local joints={}
local dashStart=0
local wasDashing=false
local function locateMotors(character)
 table.clear(joints)
 local humanoid=character:FindFirstChildOfClass("Humanoid")
 if not humanoid then return end
 local r15=humanoid.RigType==Enum.HumanoidRigType.R15
 local targets=r15 and {
  LeftHip="LeftHip",RightHip="RightHip",LeftShoulder="LeftShoulder",RightShoulder="RightShoulder",Waist="Waist"
 } or {
  LeftHip="Left Hip",RightHip="Right Hip",LeftShoulder="Left Shoulder",RightShoulder="Right Shoulder"
 }
 for _,descendant in ipairs(character:GetDescendants()) do
  if descendant:IsA("Motor6D") then
   for key,motorName in pairs(targets) do
    if descendant.Name==motorName then joints[key]=descendant end
   end
  end
 end
end
local function resetMotors()
 for _,motor in pairs(joints) do
  if motor.Parent then motor.Transform=CFrame.identity end
 end
end
local function dashAnimation()
 local char=player.Character
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 local root=char and char:FindFirstChild("HumanoidRootPart")
 local now=workspace:GetServerTimeNow()
 local dashing=hum and hum.Health>0 and root and (os.clock()<visualUntil or (player:GetAttribute("DashUntil") or 0)>now)
 if not dashing then
  if wasDashing then resetMotors() end
  wasDashing=false
  return
 end
 if not wasDashing then
  dashStart=now
  locateMotors(char)
 end
 wasDashing=true
 local grounded=math.abs(visualDirection.Y)<.5 and hum.FloorMaterial~=Enum.Material.Air
 local phase=(now-dashStart)*math.pi*17
 local swing=math.sin(phase)
 local stride=grounded and .85 or .16
 local lean=grounded and .28 or .46
 local leftHip=joints.LeftHip
 local rightHip=joints.RightHip
 local leftShoulder=joints.LeftShoulder
 local rightShoulder=joints.RightShoulder
 if leftHip then leftHip.Transform=CFrame.Angles(stride*swing,0,0) end
 if rightHip then rightHip.Transform=CFrame.Angles(-stride*swing,0,0) end
 if leftShoulder then leftShoulder.Transform=CFrame.Angles(-.45-stride*swing,0,-.1) end
 if rightShoulder then rightShoulder.Transform=CFrame.Angles(-.45+stride*swing,0,.1) end
 if joints.Waist then joints.Waist.Transform=CFrame.Angles(-lean,0,0) end
end
-- Animator updates Motor6D.Transform after PreAnimation; apply pose in PreSimulation so it is not overwritten.
RunService.PreSimulation:Connect(dashAnimation)
player.CharacterAdded:Connect(function()
 wasDashing=false
 visualUntil=0
 table.clear(joints)
end)
