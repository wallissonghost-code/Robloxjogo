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
local cameraTurn=nil
local function stopCameraTurn()
 if cameraTurn then
  local camera=cameraTurn.camera
  if camera and camera.Parent and camera.CameraType==Enum.CameraType.Scriptable then
   camera.CameraType=cameraTurn.originalType
  end
 end
 cameraTurn=nil
end
dashVisual.OnClientEvent:Connect(function(duration,dir)
 visualUntil=os.clock()+duration
 if typeof(dir)~="Vector3" then return end
 visualDirection=dir
 stopCameraTurn()
 if math.abs(dir.Y)>=.5 then return end
 local camera=workspace.CurrentCamera
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not camera or not root then return end
 local target=Vector3.new(dir.X,0,dir.Z)
 if target.Magnitude<.1 then return end
 target=target.Unit
 -- Use the actual camera offset around the character. Scriptable temporarily
 -- prevents Roblox's default camera module from undoing the yaw every frame.
 local offset=camera.CFrame.Position-root.Position
 local flat=Vector3.new(-offset.X,0,-offset.Z)
 if flat.Magnitude<.1 then
  local look=camera.CFrame.LookVector
  flat=Vector3.new(look.X,0,look.Z)
 end
 if flat.Magnitude<.1 then return end
 flat=flat.Unit
 local yaw=math.atan2(flat:Cross(target).Y,flat:Dot(target))
 if math.abs(yaw)<.035 then return end
 local oldType=camera.CameraType
 local initial=camera.CFrame
 camera.CameraType=Enum.CameraType.Scriptable
 cameraTurn={
  camera=camera,originalType=oldType,initial=initial,
  startPivot=root.Position,yaw=yaw,start=os.clock(),duration=.32
 }
end)
RunService:BindToRenderStep("AuraDashCameraFollow",Enum.RenderPriority.Camera.Value+2,function()
 local turn=cameraTurn
 if not turn then return end
 local camera=turn.camera
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not camera or workspace.CurrentCamera~=camera or not root then
  stopCameraTurn()
  return
 end
 local progress=math.clamp((os.clock()-turn.start)/turn.duration,0,1)
 local eased=progress*progress*(3-2*progress)
 local rotation=CFrame.fromAxisAngle(Vector3.yAxis,turn.yaw*eased)
 local relative=turn.initial.Position-turn.startPivot
 local position=root.Position+rotation:VectorToWorldSpace(relative)
 local look=rotation:VectorToWorldSpace(turn.initial.LookVector)
 local up=rotation:VectorToWorldSpace(turn.initial.UpVector)
 camera.CFrame=CFrame.lookAt(position,position+look,up)
 if progress>=1 then stopCameraTurn() end
end)
local COOLDOWN=3
local nextReady=0
local holding=false
local pending=false
local drag=Vector2.zero
local touchInput=nil
local lastTap=0
local tapSerial=0
local canceling=false
local moved=false
local startPos=nil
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
 local camera=workspace.CurrentCamera
 local char=player.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 if not root then return nil end
 local v=camera and camera.CFrame.LookVector or root.CFrame.LookVector
 local forward=Vector3.new(v.X,0,v.Z)
 if forward.Magnitude<.01 then
  local look=root.CFrame.LookVector
  forward=Vector3.new(look.X,0,look.Z)
 end
 if forward.Magnitude<.01 then forward=Vector3.new(0,0,-1) end
 forward=forward.Unit
 return forward,Vector3.new(-forward.Z,0,forward.X)
end
local function selectedDirection()
 local forward,right=forwardRight()
 if not forward then return nil end
 if UIS.KeyboardEnabled and not UIS.TouchEnabled then
  if UIS:IsKeyDown(Enum.KeyCode.Space) then return Vector3.yAxis end
  local x=(UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0)-(UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
  local z=(UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0)-(UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
  local move=right*x+forward*z
  return move.Magnitude>.1 and move.Unit or forward
 end
 if drag.Magnitude<.15 then return forward end
 local move=right*drag.X+forward*(-drag.Y)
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
local function execute(forcedDirection)
 if not eligible() then return end
 local dir=forcedDirection or selectedDirection()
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
-- Cancel is shown only while aiming, separated above the joystick.
local cancelButton=Instance.new("Frame")
cancelButton.Name="CancelDash";cancelButton.AnchorPoint=Vector2.new(.5,1)
cancelButton.Position=UDim2.new(1,-71,1,-255)
cancelButton.Size=UDim2.fromOffset(72,54)
cancelButton.BackgroundColor3=Color3.fromRGB(76,32,45)
cancelButton.BorderSizePixel=0;cancelButton.Visible=false;cancelButton.Parent=screen
local cancelCorner=Instance.new("UICorner")
cancelCorner.CornerRadius=UDim.new(0,14);cancelCorner.Parent=cancelButton
local cancelStroke=Instance.new("UIStroke")
cancelStroke.Color=Color3.fromRGB(219,91,111);cancelStroke.Thickness=1.5;cancelStroke.Parent=cancelButton
local cancelText=Instance.new("TextLabel")
cancelText.BackgroundTransparency=1;cancelText.Size=UDim2.fromScale(1,1)
cancelText.Text="X\\nCANCELAR";cancelText.Font=Enum.Font.GothamBold
cancelText.TextSize=12;cancelText.TextColor3=Color3.fromRGB(255,195,201)
cancelText.Parent=cancelButton
local function overCancel(position)
 local p=cancelButton.AbsolutePosition
 local s=cancelButton.AbsoluteSize
 local x,y=position.X,position.Y
 return x>=p.X-10 and x<=p.X+s.X+10 and y>=p.Y-10 and y<=p.Y+s.Y+10
end
local function resetAim()
 holding=false;touchInput=nil;drag=Vector2.zero;canceling=false;moved=false;startPos=nil
 knob.Position=UDim2.fromScale(.5,.5)
 cancelButton.Visible=false
 hide()
end
local function start()
 if not eligible() then return false end
 holding=true
 cancelButton.Visible=UIS.TouchEnabled
 return true
end
local function updateDrag(position)
 if not holding then return end
 if startPos and (Vector2.new(position.X,position.Y)-startPos).Magnitude>14 then moved=true end
 canceling=overCancel(position)
 if canceling then
  cancelButton.BackgroundColor3=Color3.fromRGB(163,42,62)
  cancelStroke.Thickness=3
  hide()
  return
 end
 cancelButton.BackgroundColor3=Color3.fromRGB(76,32,45)
 cancelStroke.Thickness=1.5
 local center=button.AbsolutePosition+button.AbsoluteSize*.5
 local offset=Vector2.new(position.X-center.X,position.Y-center.Y)
 drag=offset/45
 if drag.Magnitude>1 then drag=drag.Unit end
 knob.Position=UDim2.new(.5,drag.X*24,.5,drag.Y*24)
end
local function finish(position)
 if not holding then return end
 if position then updateDrag(position) end
 if canceling then
  lastTap=0;tapSerial+=1;resetAim();return
 end
 local direction=selectedDirection()
 local isTap=not moved
 resetAim()
 if not isTap then
  lastTap=0;tapSerial+=1
  execute(direction)
  return
 end
 local now=os.clock()
 if now-lastTap<=.32 then
  lastTap=0;tapSerial+=1
  execute(Vector3.yAxis)
 else
  lastTap=now;tapSerial+=1
  local serial=tapSerial
  task.delay(.32,function()
   if tapSerial==serial and lastTap==now then
    lastTap=0
    execute(direction)
   end
  end)
 end
end
button.InputBegan:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.Touch then
  if not touchInput and start() then
   touchInput=input
   startPos=Vector2.new(input.Position.X,input.Position.Y)
   updateDrag(input.Position)
  end
 elseif input.UserInputType==Enum.UserInputType.MouseButton1 then
  if start() then
   startPos=Vector2.new(input.Position.X,input.Position.Y)
   updateDrag(input.Position)
  end
 end
end)
UIS.InputChanged:Connect(function(input)
 if holding and (input==touchInput or (not touchInput and input.UserInputType==Enum.UserInputType.MouseMovement)) then
  updateDrag(input.Position)
 end
end)
UIS.InputEnded:Connect(function(input)
 if touchInput==input then
  finish(input.Position)
 elseif not touchInput and input.UserInputType==Enum.UserInputType.MouseButton1 and holding then
  finish(input.Position)
 elseif input.KeyCode==Enum.KeyCode.Q and holding then
  local dir=selectedDirection()
  resetAim();execute(dir)
 end
end)
UIS.InputBegan:Connect(function(input,processed)
 if not processed and input.KeyCode==Enum.KeyCode.Q then start() end
end)
RunService.RenderStepped:Connect(function()
 local remain=math.max(0,nextReady-workspace:GetServerTimeNow())
 cooldownLabel.Text=remain>.05 and string.format("%.1f",remain) or ""
 button.BackgroundColor3=remain>.05 and Color3.fromRGB(38,48,61) or Color3.fromRGB(17,43,66)
 if not holding or not eligible() or canceling then hide();return end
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
player.CharacterAdded:Connect(function() stopCameraTurn();tapSerial+=1;lastTap=0;resetAim() end)

-- Play a real Roblox running animation instead of procedural joint offsets.
-- Moving HumanoidRootPart by CFrame does not drive the default Animate walk/run state.
local sprintTrack=nil
local sprintCharacter=nil
local function stopSprint()
 if sprintTrack then
  pcall(function() sprintTrack:Stop(.08) end)
  pcall(function() sprintTrack:Destroy() end)
  sprintTrack=nil
 end
 sprintCharacter=nil
end
local function startSprint(character,humanoid)
 stopSprint()
 local animator=humanoid:FindFirstChildOfClass("Animator")
 if not animator then
  animator=Instance.new("Animator")
  animator.Parent=humanoid
 end
 local animation=Instance.new("Animation")
 -- Roblox standard R15 run and R6 run clips, selected for the avatar rig.
 animation.AnimationId=humanoid.RigType==Enum.HumanoidRigType.R15
  and "rbxassetid://507767714" or "rbxassetid://180426354"
 local ok,track=pcall(function() return animator:LoadAnimation(animation) end)
 animation:Destroy()
 if not ok or not track then
  warn("[AuraDash] Could not load sprint animation:",track)
  return
 end
 sprintTrack=track
 sprintCharacter=character
 track.Priority=Enum.AnimationPriority.Action4
 track.Looped=true
 track:Play(.06,1,1.8)
end
local sprintActive=false
RunService.Heartbeat:Connect(function()
 local character=player.Character
 local hum=character and character:FindFirstChildOfClass("Humanoid")
 local now=workspace:GetServerTimeNow()
 local active=hum and hum.Health>0 and math.abs(visualDirection.Y)<.5
  and (os.clock()<visualUntil or (player:GetAttribute("DashUntil") or 0)>now)
 if active then
  if not sprintActive or sprintCharacter~=character or not sprintTrack then
   startSprint(character,hum)
  end
  sprintActive=true
 elseif sprintActive then
  sprintActive=false
  stopSprint()
 end
end)
player.CharacterAdded:Connect(function()
 sprintActive=false
 stopSprint()
 visualUntil=0
end)
