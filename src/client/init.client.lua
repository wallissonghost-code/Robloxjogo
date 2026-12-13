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
local hotbarTools={}
local hotbarPage=1
local hotbarTotal=0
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
 slots[i]={stroke=stroke,image=image,name=name}
 button.Activated:Connect(function() selectSlot(i) end)
end
local refreshInventory
local pageButton=make("TextButton",gui,{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-150),Size=UDim2.fromOffset(105,27),BackgroundColor3=Color3.fromRGB(8,32,62),TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=12,Text="Itens 1/1",Visible=false})
round(pageButton,5)
pageButton.Activated:Connect(function()
 hotbarPage=hotbarPage%math.max(1,math.ceil(hotbarTotal/5))+1
 refreshInventory()
end)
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
 local pages=math.max(1,math.ceil(#found/5))
 hotbarPage=math.min(hotbarPage,pages)
 selectedTool=nil
 for i=1,5 do
  local tool=found[(hotbarPage-1)*5+i]
  hotbarTools[i]=tool
  local ui=slots[i]
  ui.stroke.Enabled=tool~=nil
  ui.stroke.Color=tool and tool.Parent==char and Color3.fromRGB(130,215,255) or Color3.fromRGB(235,170,65)
  ui.image.Visible=tool~=nil and tool.TextureId~=""
  ui.name.Visible=tool~=nil and tool.TextureId==""
  if tool then
   ui.image.Image=tool.TextureId
   ui.name.Text=tool:GetAttribute("AltarComponent") and ("Altar "..tool:GetAttribute("AltarId").."\nPeça "..tool:GetAttribute("ComponentSlot")) or tool.Name
   if tool.Parent==char then selectedTool=tool end
  end
 end
 drop.Visible=selectedTool~=nil and not player:GetAttribute("Meditating")
 pageButton.Visible=pages>1 and not player:GetAttribute("Meditating")
 pageButton.Text="Itens "..hotbarPage.."/"..pages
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

-- Nearby altar equipment panel; server validates ownership, distance and inventory.
local altarRemote=game:GetService("ReplicatedStorage"):WaitForChild("AuraAltarModify",15)
local altarPanel=make("Frame",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.47),Size=UDim2.fromOffset(290,315),BackgroundColor3=Color3.fromRGB(13,27,47),BorderSizePixel=0,Visible=false,ZIndex=30})
round(altarPanel,10)
local altarPanelScale=make("UIScale",altarPanel,{Scale=1})
local altarHeading=label(altarPanel,"Modificar altar",19,UDim2.fromOffset(12,8),UDim2.fromOffset(228,30))
altarHeading.ZIndex=31; altarHeading.TextXAlignment=Enum.TextXAlignment.Left
local altarClose=make("TextButton",altarPanel,{Position=UDim2.fromOffset(253,8),Size=UDim2.fromOffset(28,28),Text="X",Font=Enum.Font.GothamBold,TextSize=16,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(100,46,57),ZIndex=32})
round(altarClose,5)
local foundationInfo=label(altarPanel,"Fundação fixa | Não removível",12,UDim2.fromOffset(12,42),UDim2.fromOffset(266,23))
foundationInfo.TextXAlignment=Enum.TextXAlignment.Left; foundationInfo.ZIndex=31
local altarRows={}
local currentAltar
local function closeAltar()
 if currentAltar and altarRemote then altarRemote:FireServer("close",currentAltar) end
 altarPanel.Visible=false; currentAltar=nil
end
altarClose.Activated:Connect(closeAltar)
for slot=1,5 do
 local y=70+(slot-1)*47
 local bg=make("Frame",altarPanel,{Position=UDim2.fromOffset(10,y),Size=UDim2.fromOffset(270,42),BackgroundColor3=Color3.fromRGB(29,49,76),BorderSizePixel=0,ZIndex=31})
 round(bg,6)
 local info=label(bg,"Espaço "..slot.." - Vazio",12,UDim2.fromOffset(9,3),UDim2.fromOffset(170,36))
 info.ZIndex=32; info.TextXAlignment=Enum.TextXAlignment.Left; info.TextWrapped=true
 local button=make("TextButton",bg,{Position=UDim2.fromOffset(179,5),Size=UDim2.fromOffset(82,32),Text="Bloqueado",Font=Enum.Font.GothamBold,TextSize=12,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(55,77,104),BorderSizePixel=0,ZIndex=32})
 round(button,5)
 altarRows[slot]={info=info,button=button}
 button.Activated:Connect(function()
  if not currentAltar or not altarRemote then return end
  local action=button:GetAttribute("Action")
  if action then altarRemote:FireServer(action,currentAltar,slot) end
 end)
end
local function redrawAltar(altarId,inventory,equipped)
 currentAltar=altarId
 altarHeading.Text="Altar "..altarId.." | Modificar"
 foundationInfo.Text="Fundação fixa: peça "..(altarId==1 and "1" or "3")
 for slot,row in ipairs(altarRows) do
  local rarity=inventory[slot]
  local worn=equipped[slot]
  row.info.Text="Peça "..slot.."  |  "..(worn and ("Equipada - "..worn) or rarity and ("Disponível - "..rarity) or "Não encontrada")
  local action=worn and "unequip" or rarity and "equip" or nil
  row.button:SetAttribute("Action",action)
  row.button.Text=worn and "Remover" or rarity and "Equipar" or "Sem peça"
  row.button.BackgroundColor3=action and Color3.fromRGB(44,112,160) or Color3.fromRGB(55,77,104)
 end
 local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
 altarPanelScale.Scale=math.min(1,math.max(.48,math.min((w-20)/290,(h-24)/315)))
 altarPanel.Visible=true
end
if altarRemote then
 altarRemote.OnClientEvent:Connect(function(action,altarId,inventory,equipped)
  if action=="state" and not player:GetAttribute("Meditating") then redrawAltar(altarId,inventory,equipped) end
 end)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
 local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
 altarPanelScale.Scale=math.min(1,math.max(.48,math.min((w-20)/290,(h-24)/315)))
end)
local function refreshMeditationUi()
 local meditating=player:GetAttribute("Meditating")==true
 if meditating then closeAltar() end
 hot.Visible=not meditating
 drop.Visible=not meditating and selectedTool~=nil
 pageButton.Visible=not meditating and hotbarTotal>5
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
-- Two independent proximity actions, not overlapping Roblox prompts.
local altarAction=game:GetService("ReplicatedStorage"):WaitForChild("AuraAltarAction",15)
local altarChoices=make("Frame",gui,{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-112),Size=UDim2.fromOffset(256,43),BackgroundTransparency=1,Visible=false,ZIndex=15})
local choiceScale=make("UIScale",altarChoices,{Scale=1})
local choiceLayout=make("UIListLayout",altarChoices,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,8),HorizontalAlignment=Enum.HorizontalAlignment.Center})
local function choice(text)
 local b=make("TextButton",altarChoices,{Size=UDim2.fromOffset(122,42),Text=text,Font=Enum.Font.GothamBold,TextSize=15,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(13,37,68),BorderSizePixel=0,ZIndex=16})
 round(b,7)
 return b
end
local meditateChoice=choice("Meditar")
local modifyChoice=choice("Modificar")
local nearbyAltar
meditateChoice.Activated:Connect(function()
 if nearbyAltar and altarAction then altarAction:FireServer("meditate",nearbyAltar) end
end)
modifyChoice.Activated:Connect(function()
 if nearbyAltar and altarAction then altarAction:FireServer("modify",nearbyAltar) end
end)
task.spawn(function()
 while gui.Parent do
  nearbyAltar=nil
  local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
  if root and not player:GetAttribute("Meditating") and not altarPanel.Visible then
   local best=14
   for altarId=1,2 do
    local model=workspace:FindFirstChild("Altar "..altarId.." - "..player.UserId)
    if model then
     local distance=(root.Position-model:GetPivot().Position).Magnitude
     if distance<best then best=distance; nearbyAltar=altarId end
    end
   end
  end
  altarChoices.Visible=nearbyAltar~=nil
  choiceScale.Scale=math.min(1,math.max(.6,gui.AbsoluteSize.X/850))
  task.wait(.15)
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
