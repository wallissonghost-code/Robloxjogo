local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "AuraHUD"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.Parent = player:WaitForChild("PlayerGui")
task.spawn(function()
 for i=1,10 do
  local ok = pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack,false); StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health,false) end)
  if ok then break end
  task.wait(0.5)
 end
end)
local function make(class,parent,props)
 local obj=Instance.new(class)
 for k,v in pairs(props) do obj[k]=v end
 obj.Parent=parent
 return obj
end
local function round(obj,r)
 make("UICorner",obj,{CornerRadius=UDim.new(0,r)})
end
local function label(parent,text,size,pos,dim)
 return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamBold,TextSize=size,TextColor3=Color3.new(1,1,1),TextStrokeTransparency=0.35,Position=pos,Size=dim})
end
local stats=make("Frame",gui,{BackgroundTransparency=1,AnchorPoint=Vector2.new(0,1),Position=UDim2.new(0,12,1,-10),Size=UDim2.fromOffset(320,96)})
local level=label(stats,"Lv. 1",24,UDim2.fromOffset(0,0),UDim2.fromOffset(320,25))
level.TextXAlignment=Enum.TextXAlignment.Left
local function bar(y,color,caption)
 local outer=make("Frame",stats,{Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(320,22),BackgroundColor3=Color3.fromRGB(24,25,39),BorderSizePixel=0,ClipsDescendants=true})
 round(outer,5)
 make("UIStroke",outer,{Color=Color3.fromRGB(5,8,14),Thickness=2})
 local fill=make("Frame",outer,{Size=UDim2.fromScale(1,1),BackgroundColor3=color,BorderSizePixel=0})
 round(fill,4)
 make("UIGradient",fill,{Rotation=90,Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(145,145,145))})
 local txt=label(outer,caption,14,UDim2.fromScale(0,0),UDim2.fromScale(1,1))
 txt.ZIndex=3
 return function(value,max,prefix)
  fill.Size=UDim2.fromScale(math.clamp(value/math.max(max,1),0,1),1)
  txt.Text=prefix..math.floor(value).." / "..math.floor(max)
 end
end
local xp=bar(28,Color3.fromRGB(100,100,145),"0 / 100")
local hp=bar(54,Color3.fromRGB(45,255,0),"Vida 100 / 100")
local energy=bar(80,Color3.fromRGB(0,195,255),"Energia 100 / 100")
local title=make("Frame",gui,{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-12,0,12),Size=UDim2.fromOffset(210,40),BackgroundColor3=Color3.fromRGB(8,32,62),BackgroundTransparency=0.15,BorderSizePixel=0})
round(title,8)
label(title,"Expanda Sua Aura",17,UDim2.fromScale(0,0),UDim2.fromScale(1,1))
local coords=label(title,"X: 0 | Y: 0 | Z: 0",18,UDim2.fromOffset(0,40),UDim2.fromOffset(210,26))
coords.BackgroundTransparency=.15; coords.BackgroundColor3=Color3.fromRGB(8,32,62); round(coords,5)
local hot=make("Frame",gui,{AnchorPoint=Vector2.new(0.5,1),Position=UDim2.new(0.5,0,1,-10),Size=UDim2.fromOffset(330,64),BackgroundTransparency=1})
make("UIListLayout",hot,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,4),HorizontalAlignment=Enum.HorizontalAlignment.Center})
local remote=game:GetService("ReplicatedStorage"):WaitForChild("AuraInventory",15)
local slots={}
local selected=nil
local function selectSlot(i)
 if remote and i==1 and player:GetAttribute("SakuraOwned") then remote:FireServer("toggle",i) end
end
for i=1,5 do
 local button=make("TextButton",hot,{LayoutOrder=i,Size=UDim2.fromOffset(62,62),BackgroundColor3=Color3.fromRGB(4,27,62),BackgroundTransparency=0.18,BorderSizePixel=0,Text="",AutoButtonColor=false})
 round(button,5)
 local number=label(button,tostring(i),14,UDim2.fromOffset(5,2),UDim2.fromOffset(20,18))
 number.TextXAlignment=Enum.TextXAlignment.Left
 local stroke=make("UIStroke",button,{Color=Color3.fromRGB(130,215,255),Thickness=2,Enabled=false})
 local image=make("ImageLabel",button,{BackgroundTransparency=1,Position=UDim2.fromOffset(4,10),Size=UDim2.fromOffset(54,50),Image="rbxthumb://type=Asset&id=9742857002&w=150&h=150",Visible=false})
 slots[i]={stroke=stroke,image=image}
 button.Activated:Connect(function() selectSlot(i) end)
end
local drop=make("TextButton",gui,{AnchorPoint=Vector2.new(0.5,1),Position=UDim2.new(0.5,0,1,-80),Size=UDim2.fromOffset(90,30),BackgroundColor3=Color3.fromRGB(8,32,62),TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=14,Text="Soltar",Visible=false})
round(drop,6)
local dropScale=make("UIScale",drop,{Scale=1})
local function refreshInventory()
 local owned=player:GetAttribute("SakuraOwned")==true
 local equipped=owned and player:GetAttribute("SakuraEquipped")==true
 slots[1].image.Image=player:GetAttribute("ItemTexture") or "rbxthumb://type=Asset&id=9742857002&w=150&h=150"
 slots[1].image.Visible=owned
 slots[1].stroke.Enabled=owned
 slots[1].stroke.Color=equipped and Color3.fromRGB(130,215,255) or Color3.fromRGB(235,170,65)
 drop.Visible=equipped
end
drop.Activated:Connect(function() if remote then remote:FireServer("drop",1) end end)
player:GetAttributeChangedSignal("ItemTexture"):Connect(refreshInventory)
player:GetAttributeChangedSignal("SakuraOwned"):Connect(refreshInventory)
player:GetAttributeChangedSignal("SakuraEquipped"):Connect(refreshInventory)
refreshInventory()
local keys={Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three,Enum.KeyCode.Four,Enum.KeyCode.Five}
UIS.InputBegan:Connect(function(input,processed)
 if processed then return end
 if input.KeyCode==Enum.KeyCode.G and drop.Visible and remote then remote:FireServer("drop",1); return end
 for i,key in ipairs(keys) do if input.KeyCode==key then selectSlot(i) break end end
end)
local statScale=make("UIScale",stats,{Scale=1})
local hotScale=make("UIScale",hot,{Scale=1})
local titleScale=make("UIScale",title,{Scale=1})
local map=make("Frame",gui,{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-12,0,80),Size=UDim2.fromOffset(120,120),BackgroundColor3=Color3.fromRGB(45,75,55),BorderSizePixel=0,ClipsDescendants=true})
round(map,6)
local mapScale=make("UIScale",map,{Scale=1})
local dot=make("Frame",map,{AnchorPoint=Vector2.new(.5,.5),Size=UDim2.fromOffset(7,7),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0})
round(dot,4)
local banner=label(gui,"",16,UDim2.new(.5,0,0,55),UDim2.fromOffset(380,48))
banner.AnchorPoint=Vector2.new(.5,0); banner.TextWrapped=true; banner.Visible=false
local bannerScale=make("UIScale",banner,{Scale=1})
local function resize()
 local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
 if w<=0 or h<=0 then return end
 local margin=8
 -- Keep the status block and centered hotbar disjoint even on narrow screens.
 local s=math.min(1, h/650, (w/2-margin*2)/485)
 s=math.max(0.15,s)
 statScale.Scale=s
 hotScale.Scale=s
 dropScale.Scale=s
 drop.Position=UDim2.new(0.5,0,1,-margin-66*s)
 titleScale.Scale=math.min(1,math.max(0.4,math.min(w/650,h/650)))
 mapScale.Scale=titleScale.Scale
 map.Position=UDim2.new(1,-12,0,12+72*titleScale.Scale)
 bannerScale.Scale=math.min(1,w/500,h/400)
 -- Stats content extends to y=102; frame height matches its actual content.
 stats.Size=UDim2.fromOffset(320,102)
 stats.Position=UDim2.new(0,margin,1,-margin)
 hot.Size=UDim2.fromOffset(330,62)
 hot.Position=UDim2.new(0.5,0,1,-margin)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()
local function refresh()
 level.Text="Lv. "..tostring(player:GetAttribute("Level") or 1)
 xp(player:GetAttribute("XP") or 0,player:GetAttribute("MaxXP") or 100,"")
 energy(player:GetAttribute("Energy") or 100,player:GetAttribute("MaxEnergy") or 100,"Energia ")
end
for _,name in ipairs({"Level","XP","MaxXP","Energy","MaxEnergy"}) do player:GetAttributeChangedSignal(name):Connect(refresh) end
refresh()
local connections={}
local function characterAdded(character)
 for _,c in ipairs(connections) do c:Disconnect() end
 table.clear(connections)
 local humanoid=character:WaitForChild("Humanoid")
 if player.Character~=character then return end
 local function update() hp(humanoid.Health,humanoid.MaxHealth,"Vida ") end
 table.insert(connections,humanoid.HealthChanged:Connect(update))
 table.insert(connections,humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update))
 update()
end
player.CharacterAdded:Connect(characterAdded)
if player.Character then task.spawn(characterAdded,player.Character) end

local TextChatService=game:GetService("TextChatService")
local notice=game:GetService("ReplicatedStorage"):WaitForChild("AuraSpawnNotice",15)
local version=0
if notice then
 notice.OnClientEvent:Connect(function(message,tier,color)
  local channels=TextChatService:FindFirstChild("TextChannels")
  local channel=channels and (channels:FindFirstChild("RBXSystem") or channels:FindFirstChild("RBXGeneral"))
  if channel then pcall(function() channel:DisplaySystemMessage("[Servidor] "..message) end) end
  if tier>=3 then
   version+=1; local current=version
   banner.Text=message; banner.TextColor3=color; banner.Visible=true
   task.delay(5,function() if current==version then banner.Visible=false end end)
  end
 end)
end
task.spawn(function()
 while gui.Parent do
  local char=player.Character
  local root=char and char:FindFirstChild("HumanoidRootPart")
  if root then
   local p=root.Position
   coords.Text=string.format("X: %d | Y: %d | Z: %d",math.round(p.X),math.round(p.Y),math.round(p.Z))
   dot.Position=UDim2.fromScale(math.clamp(.5+p.X/512,0,1),math.clamp(.5+p.Z/512,0,1))
  end
  task.wait(.25)
 end
end)

local meditationRemote=game:GetService("ReplicatedStorage"):WaitForChild("AuraMeditation",15)
local lastExit=0
local function exitMeditation()
 if not meditationRemote or not player:GetAttribute("Meditating") then return end
 local t=os.clock()
 if t-lastExit<.25 then return end
 lastExit=t
 meditationRemote:FireServer("exit")
end
UIS.JumpRequest:Connect(exitMeditation)
UIS.InputBegan:Connect(function(input,processed)
 if not processed and (input.KeyCode==Enum.KeyCode.Space or input.KeyCode==Enum.KeyCode.ButtonA) then exitMeditation() end
end)
