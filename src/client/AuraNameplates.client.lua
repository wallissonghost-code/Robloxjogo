-- Lightweight world nametags and combat HUD; no global nameplate background.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local TweenService=game:GetService("TweenService")
local localPlayer=Players.LocalPlayer
local combatEvent=ReplicatedStorage:WaitForChild("AuraCombatState")
local activeOpponent=nil
local activeUntil=0
local tags={}
local titles={
 {1,"Despertar",Color3.fromRGB(190,205,224)},
 {101,"Ascensão",Color3.fromRGB(87,220,157)},
 {251,"Domínio",Color3.fromRGB(96,164,255)},
 {501,"Transcendência",Color3.fromRGB(203,130,255)},
 {751,"Supremo",Color3.fromRGB(255,197,86)},
 {1000,"Aura Absoluta",Color3.fromRGB(255,115,139)},
}
local function titleFor(level)
 local name,color=titles[1][2],titles[1][3]
 for _,tier in ipairs(titles) do
  if level>=tier[1] then name,color=tier[2],tier[3] end
 end
 return name,color
end
local function createTag(p,char)
 if tags[p] then tags[p]:Destroy() end
 local head=char:WaitForChild("Head",10)
 if not head or p.Character~=char then return end
 local hum=char:FindFirstChildOfClass("Humanoid")
 if hum then hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None end
 local gui=Instance.new("BillboardGui")
 gui.Name="AuraNameTag";gui.Adornee=head;gui.AlwaysOnTop=true
 gui.Size=UDim2.fromOffset(210,72);gui.StudsOffsetWorldSpace=Vector3.new(0,2.45,0)
 gui.MaxDistance=40;gui.ResetOnSpawn=false;gui.Parent=head
 tags[p]=gui
 local lv=Instance.new("TextLabel")
 lv.Name="Level";lv.AnchorPoint=Vector2.new(.5,0);lv.Position=UDim2.fromScale(.5,0)
 lv.Size=UDim2.fromOffset(67,23);lv.BackgroundColor3=Color3.fromRGB(44,47,65)
 lv.BackgroundTransparency=.1;lv.BorderSizePixel=0
 lv.Font=Enum.Font.GothamBold;lv.TextSize=12;lv.TextColor3=Color3.new(1,1,1)
 lv.Parent=gui
 local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(0,7);corner.Parent=lv
 local stroke=Instance.new("UIStroke");stroke.Color=Color3.fromRGB(118,125,161);stroke.Thickness=1;stroke.Parent=lv
 local name=Instance.new("TextLabel")
 name.Name="Name";name.Position=UDim2.fromOffset(0,25);name.Size=UDim2.new(1,0,0,25)
 name.BackgroundTransparency=1;name.Font=Enum.Font.GothamBold;name.TextSize=17
 name.TextColor3=Color3.fromRGB(255,255,255);name.TextStrokeColor3=Color3.fromRGB(8,12,22)
 name.TextStrokeTransparency=.15;name.Text=p.DisplayName;name.Parent=gui
 local title=Instance.new("TextLabel")
 title.Name="Title";title.Position=UDim2.fromOffset(0,49);title.Size=UDim2.new(1,0,0,20)
 title.BackgroundTransparency=1;title.Font=Enum.Font.GothamBold;title.TextSize=13
 title.TextStrokeColor3=Color3.fromRGB(10,12,22);title.TextStrokeTransparency=.2
 title.Parent=gui
 local function refresh()
  local level=math.clamp(tonumber(p:GetAttribute("Level")) or 1,1,1000)
  local caption,color=titleFor(level)
  lv.Text="LV. "..level
  title.Text=caption;title.TextColor3=color
 end
 p:GetAttributeChangedSignal("Level"):Connect(refresh)
 refresh()
end
local screen=Instance.new("ScreenGui")
screen.Name="AuraPvPHUD";screen.ResetOnSpawn=false
screen.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets
screen.Parent=localPlayer:WaitForChild("PlayerGui")
local panel=Instance.new("Frame")
panel.AnchorPoint=Vector2.new(.5,0);panel.Position=UDim2.new(.5,0,0,12)
panel.Size=UDim2.fromOffset(330,82);panel.BackgroundColor3=Color3.fromRGB(15,23,37)
panel.BackgroundTransparency=.08;panel.BorderSizePixel=0;panel.Visible=false;panel.Parent=screen
local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(0,11);corner.Parent=panel
local outline=Instance.new("UIStroke");outline.Color=Color3.fromRGB(68,84,111);outline.Thickness=1;outline.Parent=panel
local function text(name,position,size,fontSize,color)
 local label=Instance.new("TextLabel")
 label.Name=name;label.Position=position;label.Size=size
 label.BackgroundTransparency=1;label.TextXAlignment=Enum.TextXAlignment.Left
 label.Font=Enum.Font.GothamBold;label.TextSize=fontSize
 label.TextColor3=color;label.Parent=panel
 return label
end
local name=text("Opponent",UDim2.fromOffset(13,8),UDim2.fromOffset(220,23),17,Color3.new(1,1,1))
local tier=text("Title",UDim2.fromOffset(13,31),UDim2.fromOffset(250,17),11,Color3.fromRGB(220,180,255))
local flag=text("Combat",UDim2.fromOffset(241,12),UDim2.fromOffset(80,18),10,Color3.fromRGB(255,115,124))
flag.Text="EM COMBATE";flag.TextXAlignment=Enum.TextXAlignment.Right
local bar=Instance.new("Frame")
bar.Position=UDim2.fromOffset(13,59);bar.Size=UDim2.new(1,-26,0,11)
bar.BackgroundColor3=Color3.fromRGB(57,65,81);bar.BorderSizePixel=0;bar.Parent=panel
local bc=Instance.new("UICorner");bc.CornerRadius=UDim.new(1,0);bc.Parent=bar
local fill=Instance.new("Frame")
fill.Size=UDim2.fromScale(1,1);fill.BackgroundColor3=Color3.fromRGB(229,79,94)
fill.BorderSizePixel=0;fill.Parent=bar
local fc=Instance.new("UICorner");fc.CornerRadius=UDim.new(1,0);fc.Parent=fill
local hp=text("HP",UDim2.fromOffset(205,43),UDim2.fromOffset(111,16),10,Color3.fromRGB(236,239,244))
hp.TextXAlignment=Enum.TextXAlignment.Right
local healthConnections={}
local function disconnectHealth()
 for _,conn in ipairs(healthConnections) do conn:Disconnect() end
 table.clear(healthConnections)
end
local function updateHealth()
 local char=activeOpponent and activeOpponent.Character
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 local current=hum and hum.Health or 0
 local maximum=hum and hum.MaxHealth or 100
 hp.Text=string.format("%d / %d HP",math.ceil(current),math.ceil(maximum))
 TweenService:Create(fill,TweenInfo.new(.18,Enum.EasingStyle.Quad),{Size=UDim2.fromScale(math.clamp(current/math.max(maximum,1),0,1),1)}):Play()
end
local function setOpponent(opponent,deadline)
 disconnectHealth()
 activeOpponent=opponent
 activeUntil=deadline or 0
 panel.Visible=opponent~=nil
 if not opponent then return end
 local function bindCharacter(char)
  disconnectHealth()
  local hum=char:WaitForChild("Humanoid",5)
  if not hum or activeOpponent~=opponent then return end
  table.insert(healthConnections,hum.HealthChanged:Connect(updateHealth))
  table.insert(healthConnections,hum:GetPropertyChangedSignal("MaxHealth"):Connect(updateHealth))
  updateHealth()
 end
 local lv=opponent:GetAttribute("Level") or 1
 local caption,color=titleFor(lv)
 name.Text=opponent.DisplayName
 tier.Text="LV. "..lv.."  ·  "..caption
 tier.TextColor3=color
 table.insert(healthConnections,opponent:GetAttributeChangedSignal("Level"):Connect(function()
  local level=opponent:GetAttribute("Level") or 1
  local label,c=titleFor(level)
  tier.Text="LV. "..level.."  ·  "..label;tier.TextColor3=c
 end))
 table.insert(healthConnections,opponent.CharacterAdded:Connect(bindCharacter))
 if opponent.Character then task.spawn(bindCharacter,opponent.Character) end
end
combatEvent.OnClientEvent:Connect(setOpponent)
local function watch(p)
 p.CharacterAdded:Connect(function(char) createTag(p,char) end)
 if p.Character then task.spawn(createTag,p,p.Character) end
end
Players.PlayerAdded:Connect(watch)
for _,p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerRemoving:Connect(function(p)
 if tags[p] then tags[p]:Destroy();tags[p]=nil end
 if activeOpponent==p then setOpponent(nil,0) end
end)
task.spawn(function()
 while true do
  task.wait(.15)
  if activeOpponent and workspace:GetServerTimeNow()>activeUntil then setOpponent(nil,0) end
  for p,tag in pairs(tags) do
   if tag.Parent then
    tag.Enabled=not (activeOpponent and (p==localPlayer or p==activeOpponent))
   end
  end
 end
end)
