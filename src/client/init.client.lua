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
local function showToolPreview(parent,tool,z)
 local old=parent:FindFirstChild("Tool3DPreview")
 if old then old:Destroy() end
 if not tool or not tool:GetAttribute("AltarComponent") then return end
 local handle=tool:FindFirstChild("Handle")
 if not handle or not handle:IsA("BasePart") then return end
 local view=Instance.new("ViewportFrame")
 view.Name="Tool3DPreview"; view.BackgroundTransparency=1
 view.Size=UDim2.new(1,-6,1,-16); view.Position=UDim2.fromOffset(3,4)
 view.ZIndex=z or 5; view.Ambient=Color3.fromRGB(190,200,220)
 view.LightColor=Color3.fromRGB(255,255,255); view.LightDirection=Vector3.new(-1,-1,-1)
 view.Parent=parent
 local world=Instance.new("WorldModel"); world.Parent=view
 local copy=handle:Clone()
 for _,child in ipairs(copy:GetDescendants()) do
  if child:IsA("ParticleEmitter") or child:IsA("PointLight") or child:IsA("Highlight") or child:IsA("ProximityPrompt") or child:IsA("Script") or child:IsA("LocalScript") then child:Destroy() end
 end
 copy.Anchored=true; copy.Transparency=0
 copy.CFrame=CFrame.Angles(math.rad(-18),math.rad(35),0)
 copy.Parent=world
 local camera=Instance.new("Camera"); camera.Parent=view; view.CurrentCamera=camera
 local radius=math.max(copy.Size.X,copy.Size.Y,copy.Size.Z)
 camera.CFrame=CFrame.lookAt(Vector3.new(radius*1.35,radius*.8,radius*2.1),Vector3.zero)
end
local slots={}
local hotbarTools={}
local hotbarTotal=0
local backpackOpen=false
local backpackEntries={}
local backpackTools={}
local refreshInventory
local function selectSlot(i)
 local tool=hotbarTools[i]
 if not tool then return end
 local hum=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
 if not hum then return end
 if tool.Parent==player.Character then hum:UnequipTools()
 elseif tool.Parent==player:FindFirstChildOfClass("Backpack") then hum:EquipTool(tool) end
end
for i=1,5 do
 local button=make("TextButton",hot,{LayoutOrder=i,Size=UDim2.fromOffset(62,62),BackgroundColor3=Color3.fromRGB(4,27,62),BackgroundTransparency=0.18,BorderSizePixel=0,Text="",AutoButtonColor=false})
 round(button,5)
 local number=label(button,tostring(i),14,UDim2.fromOffset(5,2),UDim2.fromOffset(20,18))
 number.TextXAlignment=Enum.TextXAlignment.Left
 local stroke=make("UIStroke",button,{Color=Color3.fromRGB(130,215,255),Thickness=2,Enabled=false})
 local image=make("ImageLabel",button,{BackgroundTransparency=1,Position=UDim2.fromOffset(4,10),Size=UDim2.fromOffset(54,50),Visible=false})
 local name=label(button,"",10,UDim2.fromOffset(2,33),UDim2.fromOffset(58,24))
 name.TextWrapped=true; name.Visible=false
 slots[i]={stroke=stroke,image=image,name=name,button=button}
 button.Activated:Connect(function() selectSlot(i) end)
end
local bagButton=make("TextButton",hot,{LayoutOrder=6,Size=UDim2.fromOffset(62,62),BackgroundColor3=Color3.fromRGB(13,44,76),BackgroundTransparency=.08,BorderSizePixel=0,Text="▣",TextColor3=Color3.fromRGB(192,222,246),Font=Enum.Font.GothamBold,TextSize=29,AutoButtonColor=true})
round(bagButton,5)
local bagNumber=label(bagButton,"6",13,UDim2.fromOffset(5,2),UDim2.fromOffset(20,18)); bagNumber.TextXAlignment=Enum.TextXAlignment.Left
local bagCount=label(bagButton,"",10,UDim2.fromOffset(24,44),UDim2.fromOffset(34,15)); bagCount.TextColor3=Color3.fromRGB(169,204,229)
local bagPanel=make("Frame",gui,{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-86),Size=UDim2.fromOffset(392,192),BackgroundColor3=Color3.fromRGB(11,27,49),BorderSizePixel=0,Visible=false,ZIndex=20})
round(bagPanel,9)
local bagPanelScale=make("UIScale",bagPanel,{Scale=1})
local bagHeader=label(bagPanel,"MOCHILA",15,UDim2.fromOffset(12,7),UDim2.fromOffset(200,24));bagHeader.ZIndex=21;bagHeader.TextXAlignment=Enum.TextXAlignment.Left
local bagClose=make("TextButton",bagPanel,{Position=UDim2.fromOffset(352,6),Size=UDim2.fromOffset(32,28),BackgroundColor3=Color3.fromRGB(76,41,57),BorderSizePixel=0,Text="X",Font=Enum.Font.GothamBold,TextColor3=Color3.new(1,1,1),TextSize=15,ZIndex=22})
round(bagClose,5)
bagClose.Activated:Connect(function() backpackOpen=false; bagPanel.Visible=false end)
local bagScroll=make("ScrollingFrame",bagPanel,{Position=UDim2.fromOffset(10,40),Size=UDim2.fromOffset(372,143),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollingDirection=Enum.ScrollingDirection.Y,CanvasSize=UDim2.fromOffset(0,0),ZIndex=21})
local bagGrid=make("UIGridLayout",bagScroll,{CellSize=UDim2.fromOffset(66,61),CellPadding=UDim2.fromOffset(7,7),SortOrder=Enum.SortOrder.LayoutOrder})
bagGrid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
 bagScroll.CanvasSize=UDim2.fromOffset(0,bagGrid.AbsoluteContentSize.Y+6)
end)
local function equipBackpackTool(tool)
 local hum=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
 if not hum or not tool then return end
 if tool.Parent==player.Character then hum:UnequipTools()
 elseif tool.Parent==player:FindFirstChildOfClass("Backpack") then hum:EquipTool(tool) end
 backpackOpen=false; bagPanel.Visible=false
end
local function drawBackpack()
 for _,entry in ipairs(backpackEntries) do entry:Destroy() end
 table.clear(backpackEntries)
 for i,tool in ipairs(backpackTools) do
  local tile=make("TextButton",bagScroll,{LayoutOrder=i,Size=UDim2.fromOffset(66,61),BackgroundColor3=Color3.fromRGB(28,55,88),BorderSizePixel=0,Text="",ZIndex=22})
  round(tile,5)
  local num=label(tile,tostring(i+5),10,UDim2.fromOffset(4,2),UDim2.fromOffset(25,14));num.ZIndex=23;num.TextXAlignment=Enum.TextXAlignment.Left
  local itemName=tool:GetAttribute("AltarComponent") and ("Altar "..tostring(tool:GetAttribute("AltarId")).."\nPeça "..tostring(tool:GetAttribute("ComponentSlot"))) or tool.Name
  local name=label(tile,itemName,10,UDim2.fromOffset(3,18),UDim2.fromOffset(60,39));name.ZIndex=23;name.TextWrapped=true
  showToolPreview(tile,tool,23)
  tile.Activated:Connect(function() equipBackpackTool(tool) end)
  table.insert(backpackEntries,tile)
 end
 bagHeader.Text="MOCHILA  ·  "..tostring(#backpackTools).." itens"
end
local function toggleBackpack()
 backpackOpen=not backpackOpen
 bagPanel.Visible=backpackOpen and not player:GetAttribute("Meditating")
 if backpackOpen then drawBackpack() end
end
bagButton.Activated:Connect(toggleBackpack)
local drop=make("TextButton",gui,{AnchorPoint=Vector2.new(0.5,1),Position=UDim2.new(0.5,0,1,-80),Size=UDim2.fromOffset(90,30),BackgroundColor3=Color3.fromRGB(8,32,62),TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=14,Text="Soltar",Visible=false})
round(drop,6)
local dropScale=make("UIScale",drop,{Scale=1})
local selectedTool
refreshInventory=function()
 local bag=player:FindFirstChildOfClass("Backpack")
 local char=player.Character
 local found={}
 if bag then for _,obj in ipairs(bag:GetChildren()) do if obj:IsA("Tool") then table.insert(found,obj) end end end
 if char then for _,obj in ipairs(char:GetChildren()) do if obj:IsA("Tool") then table.insert(found,obj) end end end
 table.sort(found,function(a,b)
  local function rank(tool)
   if tool:GetAttribute("AltarComponent") then return 100+(tool:GetAttribute("AltarId") or 0)*10+(tool:GetAttribute("ComponentSlot") or 0) end
   return 0
  end
  if rank(a)==rank(b) then return a.Name<b.Name end
  return rank(a)<rank(b)
 end)
 hotbarTotal=#found
 table.clear(backpackTools)
 for i=6,#found do table.insert(backpackTools,found[i]) end
 bagCount.Text=#backpackTools>0 and tostring(#backpackTools) or ""
 selectedTool=nil
 for _,tool in ipairs(found) do if tool.Parent==char then selectedTool=tool end end
 for i=1,5 do
  local tool=found[i]
  hotbarTools[i]=tool
  local ui=slots[i]
  if ui.previewTool~=tool then
   showToolPreview(ui.button,tool,5)
   ui.previewTool=tool
  end
  ui.stroke.Enabled=tool~=nil
  ui.stroke.Color=tool and tool.Parent==char and Color3.fromRGB(130,215,255) or Color3.fromRGB(235,170,65)
  ui.image.Visible=tool~=nil and tool.TextureId~=""
  ui.name.Visible=tool~=nil and tool.TextureId=="" and not tool:GetAttribute("AltarComponent")
  if tool then
   ui.image.Image=tool.TextureId
   ui.name.Text=tool:GetAttribute("AltarComponent") and ("Altar "..tool:GetAttribute("AltarId").."\nPeça "..tool:GetAttribute("ComponentSlot")) or tool.Name

  end
 end
 drop.Visible=selectedTool~=nil and not player:GetAttribute("Meditating")
 if backpackOpen then drawBackpack() end
end
local function dropSelected()
 if not selectedTool then return end
 if selectedTool:GetAttribute("AltarComponent") then
  local componentRemote=game:GetService("ReplicatedStorage"):FindFirstChild("AuraComponentDrop")
  if componentRemote then componentRemote:FireServer(selectedTool:GetAttribute("AltarId"),selectedTool:GetAttribute("ComponentSlot")) end
 elseif remote then remote:FireServer("drop",1) end
end
drop.Activated:Connect(dropSelected)
local inventoryConnections={}
local function bindInventory()
 for _,conn in ipairs(inventoryConnections) do conn:Disconnect() end
 table.clear(inventoryConnections)
 local bag=player:WaitForChild("Backpack")
 local char=player.Character
 for _,container in ipairs({bag,char}) do
  if container then
   table.insert(inventoryConnections,container.ChildAdded:Connect(function() task.defer(refreshInventory) end))
   table.insert(inventoryConnections,container.ChildRemoved:Connect(function() task.defer(refreshInventory) end))
  end
 end
 refreshInventory()
end
player.CharacterAdded:Connect(function() task.defer(bindInventory) end)
task.defer(bindInventory)
local keys={Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three,Enum.KeyCode.Four,Enum.KeyCode.Five}
UIS.InputBegan:Connect(function(input,processed)
 if processed then return end
 if input.KeyCode==Enum.KeyCode.G and drop.Visible then dropSelected(); return end
 if input.KeyCode==Enum.KeyCode.Six then toggleBackpack(); return end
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
 hot.Size=UDim2.fromOffset(392,62)
 bagPanelScale.Scale=s
 bagPanel.Position=UDim2.new(.5,0,1,-margin-72*s)
 hot.Position=UDim2.new(0.5,0,1,-margin)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()
local function refresh()
 level.Text="Lv. "..tostring(player:GetAttribute("Level") or 1)
 xp(player:GetAttribute("XP") or 0,player:GetAttribute("MaxXP") or 100,"Aura ")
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

-- Compact landscape altar workshop with a real 3D ViewportFrame preview.
local altarRemote=game:GetService("ReplicatedStorage"):WaitForChild("AuraAltarModify",15)
local altarPanel=make("Frame",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.48),Size=UDim2.fromOffset(650,352),BackgroundColor3=Color3.fromRGB(11,22,39),BorderSizePixel=0,Visible=false,ZIndex=30})
round(altarPanel,12)
local altarPanelScale=make("UIScale",altarPanel,{Scale=1})
local altarHeading=label(altarPanel,"Altar | Modificar",22,UDim2.fromOffset(18,9),UDim2.fromOffset(400,30))
altarHeading.ZIndex=31; altarHeading.TextXAlignment=Enum.TextXAlignment.Left
local altarClose=make("TextButton",altarPanel,{Position=UDim2.fromOffset(607,10),Size=UDim2.fromOffset(32,30),Text="X",Font=Enum.Font.GothamBold,TextSize=17,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(105,47,62),ZIndex=33})
round(altarClose,6)
local foundationInfo=label(altarPanel,"Fundação permanente",12,UDim2.fromOffset(18,40),UDim2.fromOffset(370,22))
foundationInfo.ZIndex=31; foundationInfo.TextColor3=Color3.fromRGB(159,188,214); foundationInfo.TextXAlignment=Enum.TextXAlignment.Left
local previewBg=make("Frame",altarPanel,{Position=UDim2.fromOffset(14,68),Size=UDim2.fromOffset(354,264),BackgroundColor3=Color3.fromRGB(19,36,56),BorderSizePixel=0,ZIndex=31})
round(previewBg,9)
local preview=make("ViewportFrame",previewBg,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Ambient=Color3.fromRGB(140,160,190),LightColor=Color3.fromRGB(220,235,255),LightDirection=Vector3.new(-1,-1,-1),ZIndex=32})
local previewWorld=Instance.new("WorldModel"); previewWorld.Parent=preview
local previewCamera=Instance.new("Camera"); previewCamera.Parent=preview; preview.CurrentCamera=previewCamera
local previewTitle=label(previewBg,"PRÉVIA 3D · FUNDAÇÃO FIXA",11,UDim2.fromOffset(10,8),UDim2.fromOffset(330,20))
previewTitle.ZIndex=33; previewTitle.TextColor3=Color3.fromRGB(164,193,221); previewTitle.TextXAlignment=Enum.TextXAlignment.Left
local previewNote=label(previewBg,"Toque nos espaços para destacar as peças",11,UDim2.fromOffset(8,235),UDim2.fromOffset(340,20))
previewNote.ZIndex=33; previewNote.TextColor3=Color3.fromRGB(164,193,221)
local gridTitle=label(altarPanel,"COMPONENTES  ·  0/8",12,UDim2.fromOffset(384,68),UDim2.fromOffset(244,20))
gridTitle.ZIndex=32; gridTitle.TextXAlignment=Enum.TextXAlignment.Left
local slotButtons={}
local currentAltar,selectedSlot= nil,1
local currentInventory,currentEquipped={},{}
local previewModel
local previewParts={}
local function refreshPreview()
 if not previewModel then return end
 for slot,parts in pairs(previewParts) do
  local rarity=currentEquipped[slot]
  for _,part in ipairs(parts) do
   part.Transparency=rarity and .02 or (selectedSlot==slot and .62 or .9)
   part.Color=rarity and ({Comum=Color3.fromRGB(190,200,215),Incomum=Color3.fromRGB(64,215,115),Raro=Color3.fromRGB(67,149,255),["Épico"]=Color3.fromRGB(180,92,255),["Lendário"]=Color3.fromRGB(255,191,62),["Mítico"]=Color3.fromRGB(255,80,85),Secreto=Color3.fromRGB(255,75,211)})[rarity] or Color3.fromRGB(75,123,161)
  end
 end
end
local function buildPreview(altarId)
 previewWorld:ClearAllChildren()
 previewParts={}
 previewModel=nil
 local own=workspace:FindFirstChild("Altar "..altarId.." - "..player.UserId)
 if not own then return end
 local model=own:Clone()
 for _,obj in ipairs(model:GetDescendants()) do
  if obj:IsA("Script") or obj:IsA("LocalScript") or obj:IsA("ProximityPrompt") or obj:IsA("ParticleEmitter") or obj:IsA("PointLight") or obj:IsA("Highlight") then obj:Destroy() end
 end
 model.Parent=previewWorld
 previewModel=model
 local foundation=altarId==1 and 1 or 3
 local n=0
 for i=1,9 do
  if i~=foundation then
   n+=1
   previewParts[n]={}
   for _,part in ipairs(model:GetDescendants()) do
    if part:IsA("BasePart") and part:GetAttribute("InspectIndex")==i then
     table.insert(previewParts[n],part)
    end
   end
  end
 end
 local cf,size=model:GetBoundingBox()
 local extent=math.max(size.X,size.Y,size.Z)
 previewCamera.FieldOfView=45
 previewCamera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(extent*.9,extent*.75,extent*1.3),cf.Position)
 refreshPreview()
end
local function closeAltar()
 if currentAltar and altarRemote then altarRemote:FireServer("close",currentAltar) end
 altarPanel.Visible=false; currentAltar=nil
 previewWorld:ClearAllChildren(); previewModel=nil
end
altarClose.Activated:Connect(closeAltar)
local function updateAltarSlotIcon(slot,row)
 local old=row.button:FindFirstChild("ComponentIcon3D")
 if old then old:Destroy() end
 local source=previewParts[slot]
 if not source or #source==0 then return end
 local view=Instance.new("ViewportFrame")
 view.Name="ComponentIcon3D"; view.BackgroundTransparency=1
 view.Position=UDim2.fromOffset(3,5); view.Size=UDim2.fromOffset(52,35)
 view.Ambient=Color3.fromRGB(180,190,210)
 view.LightColor=Color3.new(1,1,1); view.LightDirection=Vector3.new(-1,-1,-1)
 view.ZIndex=33; view.Parent=row.button
 local world=Instance.new("WorldModel"); world.Parent=view
 local model=Instance.new("Model"); model.Parent=world
 for _,part in ipairs(source) do
  local copy=part:Clone()
  for _,child in ipairs(copy:GetDescendants()) do
   if child:IsA("ParticleEmitter") or child:IsA("PointLight") or child:IsA("Highlight") or child:IsA("ProximityPrompt") or child:IsA("Script") or child:IsA("LocalScript") then child:Destroy() end
  end
  copy.Transparency=0; copy.Anchored=true; copy.CanCollide=false
  copy.Parent=model
 end
 local box,size=model:GetBoundingBox()
 local center=box.Position
 model:PivotTo(CFrame.new(-center)*model:GetPivot())
 local radius=math.max(size.X,size.Y,size.Z,.2)
 local camera=Instance.new("Camera"); camera.FieldOfView=45; camera.Parent=view; view.CurrentCamera=camera
 camera.CFrame=CFrame.lookAt(Vector3.new(radius*1.1,radius*.75,radius*1.9),Vector3.zero)
end
local slotInfo,slotAction
local function makeSlot(slot)
 local x=384+((slot-1)%4)*64
 local y=94+math.floor((slot-1)/4)*62
 local button=make("TextButton",altarPanel,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(58,56),Text="",BackgroundColor3=Color3.fromRGB(30,50,76),BorderSizePixel=0,ZIndex=32})
 round(button,7)
 local number=label(button,tostring(slot),10,UDim2.fromOffset(3,2),UDim2.fromOffset(16,14)); number.ZIndex=35; number.TextXAlignment=Enum.TextXAlignment.Left
 local status=label(button,"Vazio",9,UDim2.fromOffset(0,40),UDim2.fromOffset(58,14)); status.ZIndex=35
 slotButtons[slot]={button=button,status=status}
 button.Activated:Connect(function()
  selectedSlot=slot
  refreshPreview()
  for i,row in ipairs(slotButtons) do
   row.button.BackgroundColor3=i==slot and Color3.fromRGB(40,106,157) or Color3.fromRGB(30,50,76)
  end
  local rarity=currentEquipped[slot] or currentInventory[slot]
  local state=currentEquipped[slot] and "Equipada" or currentInventory[slot] and "Disponível" or "Não encontrada"
  slotInfo.Text="Peça "..slot.." · "..state..(rarity and (" · "..rarity) or "")
  slotAction.Text=currentEquipped[slot] and "Remover" or currentInventory[slot] and "Equipar" or "Sem peça"
  slotAction:SetAttribute("Action",currentEquipped[slot] and "unequip" or currentInventory[slot] and "equip" or nil)
  slotAction.BackgroundColor3=(currentEquipped[slot] or currentInventory[slot]) and Color3.fromRGB(42,120,177) or Color3.fromRGB(55,73,95)
 end)
end
-- Declared before slot creation so callbacks bind the same controls.
slotInfo=label(altarPanel,"Selecione uma peça",12,UDim2.fromOffset(385,227),UDim2.fromOffset(248,34))
slotInfo.ZIndex=32; slotInfo.TextWrapped=true; slotInfo.TextXAlignment=Enum.TextXAlignment.Left
slotAction=make("TextButton",altarPanel,{Position=UDim2.fromOffset(384,273),Size=UDim2.fromOffset(248,47),Text="Sem peça",Font=Enum.Font.GothamBold,TextSize=16,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(55,73,95),BorderSizePixel=0,ZIndex=32})
round(slotAction,7)
slotAction.Activated:Connect(function()
 local action=slotAction:GetAttribute("Action")
 if action and currentAltar and altarRemote then altarRemote:FireServer(action,currentAltar,selectedSlot) end
end)
for slot=1,8 do makeSlot(slot) end
local function redrawAltar(altarId,inventory,equipped)
 local changed=currentAltar~=altarId
 currentAltar=altarId
 currentInventory=inventory or {}; currentEquipped=equipped or {}
 altarHeading.Text="Altar "..altarId.." | Modificar"
 foundationInfo.Text="Fundação fixa: peça "..(altarId==1 and "1" or "3").." · 8 espaços equipáveis"
 local used=0
 for slot,row in ipairs(slotButtons) do
  local worn=currentEquipped[slot]
  local rarity=currentInventory[slot]
  if worn then used+=1 end
  row.status.Text=worn and "Ativo" or rarity and "Pronto" or "Vazio"
  row.status.TextColor3=worn and Color3.fromRGB(106,230,158) or rarity and Color3.fromRGB(136,204,255) or Color3.fromRGB(151,165,185)
  row.button.BackgroundColor3=slot==selectedSlot and Color3.fromRGB(40,106,157) or Color3.fromRGB(30,50,76)
 end
 gridTitle.Text="COMPONENTES  ·  "..used.."/8"
 if changed or not previewModel then
  buildPreview(altarId)
  for slot,row in ipairs(slotButtons) do updateAltarSlotIcon(slot,row) end
 else refreshPreview() end
 local rarity=currentEquipped[selectedSlot] or currentInventory[selectedSlot]
 local state=currentEquipped[selectedSlot] and "Equipada" or currentInventory[selectedSlot] and "Disponível" or "Não encontrada"
 slotInfo.Text="Peça "..selectedSlot.." · "..state..(rarity and (" · "..rarity) or "")
 slotAction.Text=currentEquipped[selectedSlot] and "Remover" or currentInventory[selectedSlot] and "Equipar" or "Sem peça"
 slotAction:SetAttribute("Action",currentEquipped[selectedSlot] and "unequip" or currentInventory[selectedSlot] and "equip" or nil)
 slotAction.BackgroundColor3=(currentEquipped[selectedSlot] or currentInventory[selectedSlot]) and Color3.fromRGB(42,120,177) or Color3.fromRGB(55,73,95)
 local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
 altarPanelScale.Scale=math.min(1,math.max(.45,math.min((w-18)/650,(h-18)/352)))
 altarPanel.Visible=true
end
if altarRemote then
 altarRemote.OnClientEvent:Connect(function(action,altarId,inventory,equipped)
  if action=="state" and not player:GetAttribute("Meditating") then redrawAltar(altarId,inventory,equipped) end
 end)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
 local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
 altarPanelScale.Scale=math.min(1,math.max(.45,math.min((w-18)/650,(h-18)/352)))
end)
task.spawn(function()
 while gui.Parent do
  if currentAltar and altarPanel.Visible then
   local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
   local own=workspace:FindFirstChild("Altar "..currentAltar.." - "..player.UserId)
   if not root or not own or (root.Position-own:GetPivot().Position).Magnitude>18 then closeAltar() end
  end
  task.wait(.3)
 end
end)
local function refreshMeditationUi()
 local meditating=player:GetAttribute("Meditating")==true
 if meditating then closeAltar() end
 hot.Visible=not meditating
 drop.Visible=not meditating and selectedTool~=nil
 if meditating then backpackOpen=false end
 bagPanel.Visible=backpackOpen and not meditating
 altarPanel.Visible=altarPanel.Visible and not meditating
end
player:GetAttributeChangedSignal("Meditating"):Connect(refreshMeditationUi)
player:GetAttributeChangedSignal("SakuraEquipped"):Connect(refreshMeditationUi)
refreshMeditationUi()
task.spawn(function()
 while gui.Parent do
  if currentAltar and altarPanel.Visible then
   local char=player.Character
   local root=char and char:FindFirstChild("HumanoidRootPart")
   local folder=workspace:FindFirstChild("AssetGallery")
   local own=workspace:FindFirstChild("Altar "..currentAltar.." - "..player.UserId)
   if not root or not own or (root.Position-own:GetPivot().Position).Magnitude>18 then closeAltar() end
  end
  task.wait(.3)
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


-- Owner-only visual inspector. All changes are local and reversible.
local inspectorRemote=game:GetService("ReplicatedStorage"):WaitForChild("AuraAssetInspector",15)
if inspectorRemote then
 local panel=make("Frame",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.22,.46),Size=UDim2.fromOffset(238,250),BackgroundColor3=Color3.fromRGB(13,27,47),BackgroundTransparency=.32,BorderSizePixel=0,Visible=false,ZIndex=20})
 round(panel,10)
 local panelScale=make("UIScale",panel,{Scale=1})
 local heading=label(panel,"Inspecionar",17,UDim2.fromOffset(12,8),UDim2.fromOffset(188,25)); heading.ZIndex=21; heading.TextXAlignment=Enum.TextXAlignment.Left
 local close=make("TextButton",panel,{Position=UDim2.fromOffset(201,7),Size=UDim2.fromOffset(29,27),Text="X",Font=Enum.Font.GothamBold,TextSize=18,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(80,45,55),ZIndex=22});round(close,5)
 local info=label(panel,"",12,UDim2.fromOffset(12,34),UDim2.fromOffset(214,24));info.ZIndex=21;info.TextXAlignment=Enum.TextXAlignment.Left
 local scrolling=make("ScrollingFrame",panel,{Position=UDim2.fromOffset(10,62),Size=UDim2.fromOffset(218,144),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ZIndex=21})
 local grid=make("UIGridLayout",scrolling,{CellSize=UDim2.fromOffset(35,32),CellPadding=UDim2.fromOffset(7,7),SortOrder=Enum.SortOrder.LayoutOrder})
 local restore=make("TextButton",panel,{Position=UDim2.fromOffset(10,211),Size=UDim2.fromOffset(218,30),Text="Restaurar todas",Font=Enum.Font.GothamBold,TextSize=14,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(42,79,118),ZIndex=21});round(restore,6)
 local currentModel,parts={},{}
 local hidden={}
 local function restoreAll()
  for _,part in pairs(parts) do if part and part.Parent then part.LocalTransparencyModifier=0 end end
  hidden={}
 end
 local function dismiss() restoreAll();panel.Visible=false;currentModel=nil;parts={} end
 close.Activated:Connect(dismiss)
 restore.Activated:Connect(function()
  restoreAll()
  for _,obj in ipairs(scrolling:GetChildren()) do
   if obj:IsA("TextButton") then obj.BackgroundColor3=Color3.fromRGB(39,61,89) end
  end
  info.Text="Todas as peças restauradas"
 end)
 local function openInspector(name,count)
  dismiss()
  local gallery=workspace:FindFirstChild("AssetGallery")
  local model=gallery and gallery:FindFirstChild(name)
  if not model then return end
  currentModel=model
  for _,obj in ipairs(model:GetDescendants()) do
   if obj:IsA("BasePart") and obj:GetAttribute("InspectIndex") then
    parts[obj:GetAttribute("InspectIndex")]=obj
   end
  end
  for _,obj in ipairs(scrolling:GetChildren()) do if obj:IsA("TextButton") then obj:Destroy() end end
  heading.Text=name.." — Peças"
  info.Text=tostring(count).." peças | Toque para ocultar"
  for i=1,count do
   local part=parts[i]
   local button=make("TextButton",scrolling,{LayoutOrder=i,Text=tostring(i),Font=Enum.Font.GothamBold,TextSize=14,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(39,61,89),BackgroundTransparency=.18,BorderSizePixel=0,ZIndex=22})
   round(button,5)
   if not part then button.Text=tostring(i).."×"; button.BackgroundColor3=Color3.fromRGB(75,48,52); button.AutoButtonColor=false end
   button.Activated:Connect(function()
    if not part or not part.Parent then return end
    hidden[i]=not hidden[i]
    part.LocalTransparencyModifier=hidden[i] and 1 or 0
    button.BackgroundColor3=hidden[i] and Color3.fromRGB(138,54,59) or Color3.fromRGB(39,61,89)
    local ids={}
    for id,yes in pairs(hidden) do if yes then table.insert(ids,id) end end
    table.sort(ids)
    info.Text=#ids>0 and ("Ocultas: "..table.concat(ids,", ")) or "Nenhuma peça oculta"
   end)
  end
  local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
  panelScale.Scale=math.min(1,math.max(.55,math.min((w-20)/238,(h-30)/250)))
  panel.Position=UDim2.fromScale(w<650 and .22 or .15,.46)
  panel.Visible=true
 end
 inspectorRemote.OnClientEvent:Connect(openInspector)
 gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
  local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
  panelScale.Scale=math.min(1,math.max(.55,math.min((w-20)/238,(h-30)/250)))
 end)
 player.CharacterRemoving:Connect(dismiss)
end
