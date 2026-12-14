-- Central mystical lobby; visual-only shops, no invented economy or purchases.
-- The creator's original edited stall stays untouched and remains the abilities shop.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local root = Instance.new("Folder")
root.Name = "AuraCentralLobby"
root.Parent = Workspace

local function part(name,size,cf,color,material,shape,collide)
    local p=Instance.new("Part")
    p.Name=name; p.Anchored=true; p.Size=size; p.CFrame=cf
    p.Color=color; p.Material=material or Enum.Material.SmoothPlastic
    if shape then p.Shape=shape end
    p.CanCollide=collide~=false; p.CastShadow=true; p.Parent=root
    return p
end
local stone=Color3.fromRGB(104,105,117)
local lightStone=Color3.fromRGB(151,147,159)
local grass=Color3.fromRGB(45,82,69)
local glow=Color3.fromRGB(113,183,245)
-- Spawn is at (0,0.5,0); keep a level, walkable plaza.
part("PlazaFoundation",Vector3.new(84,.35,78),CFrame.new(0,.02,-13),grass,Enum.Material.Grass)
part("CentralStoneCircle",Vector3.new(.22,27,27),CFrame.new(0,.25,0)*CFrame.Angles(0,0,math.rad(90)),stone,Enum.Material.Slate,Enum.PartType.Cylinder)
part("InnerSpawnCircle",Vector3.new(.24,18,18),CFrame.new(0,.39,0)*CFrame.Angles(0,0,math.rad(90)),lightStone,Enum.Material.Marble,Enum.PartType.Cylinder)
local function path(name,x,z,w,d)
    part(name,Vector3.new(w,.16,d),CFrame.new(x,.21,z),lightStone,Enum.Material.Cobblestone)
end
path("PathToAbilities",12,-8,22,7)
path("PathToPotions",-12,-8,22,7)
path("PathToUpgrades",0,-19,7,26)
path("IslandExit",0,22,9,25)
local function lantern(x,z)
    part("LanternPost",Vector3.new(.5,6,.5),CFrame.new(x,3,z),Color3.fromRGB(66,54,54),Enum.Material.Wood)
    local crystal=part("AuraLantern",Vector3.new(1.8,2.2,1.8),CFrame.new(x,6.6,z),glow,Enum.Material.Neon,Enum.PartType.Ball,false)
    local l=Instance.new("PointLight");l.Color=glow;l.Range=13;l.Brightness=.8;l.Parent=crystal
end
for _,v in ipairs({{-14,9},{14,9},{-16,-20},{16,-20},{-32,-3},{32,-3}}) do lantern(v[1],v[2]) end
local function tree(x,z)
    part("SakuraTrunk",Vector3.new(1.7,8,1.7),CFrame.new(x,4,z),Color3.fromRGB(88,61,70),Enum.Material.Wood)
    for i=1,3 do
        local canopy=part("SakuraCanopy",Vector3.new(7+i,5+i,7+i),CFrame.new(x+(i-2)*1.6,9+(i%2),z+(i-2)*.8),Color3.fromRGB(197,119+i*13,172+i*8),Enum.Material.SmoothPlastic,Enum.PartType.Ball,false)
        canopy.Transparency=.12
    end
end
for _,v in ipairs({{-35,21},{35,21},{-35,-37},{35,-37}}) do tree(v[1],v[2]) end

local stall=Workspace:WaitForChild("LobbyAssetPreview_100153971169388",75)
if not stall then warn("[AuraLobby] Original wooden stall unavailable; plaza built without shop clones.");return end
-- Existing stall is the abilities vendor, located near (+22,-14).
local originalCF=stall:GetPivot()
local originals=stall:GetBoundingBox()
local _,stallSize=stall:GetBoundingBox()
local shopSpecs={
    {name="Habilidades",position=Vector3.new(22,0,-14),color=Color3.fromRGB(111,180,255),npc="LobbyStallVendor"},
    {name="Pocoes",position=Vector3.new(-22,0,-14),color=Color3.fromRGB(155,239,175),npc="AuraPotionVendor"},
    {name="Melhorias",position=Vector3.new(0,0,-35),color=Color3.fromRGB(237,191,111),npc="AuraUpgradeVendor"}
}
local originalCenter=select(1,stall:GetBoundingBox()).Position
local function makeSign(spec,center,size)
    local sign=part("Sign_"..spec.name,Vector3.new(math.min(12,size.X*.9),2.1,.35),
        CFrame.new(center.X,center.Y+size.Y*.5+.6,center.Z-size.Z*.5-.5),
        Color3.fromRGB(36,40,51),Enum.Material.Wood,false)
    local gui=Instance.new("SurfaceGui");gui.Face=Enum.NormalId.Front;gui.PixelsPerStud=55;gui.Parent=sign
    local t=Instance.new("TextLabel");t.Size=UDim2.fromScale(1,1);t.BackgroundTransparency=1
    t.Text=spec.name=="Pocoes" and "POÇÕES" or string.upper(spec.name)
    t.Font=Enum.Font.GothamBold;t.TextScaled=true;t.TextColor3=spec.color;t.Parent=gui
end
local function createVendor(spec,center,size)
    local ok,model=pcall(function()
        return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"),Enum.HumanoidRigType.R15)
    end)
    if not ok or not model then warn("[AuraLobby] Vendor rig failed for "..spec.name);return end
    model.Name=spec.npc
    for _,obj in ipairs(model:GetDescendants()) do
        if obj:IsA("BasePart") then obj.CanCollide=false;obj.CanTouch=false end
    end
    local hrp=model:FindFirstChild("HumanoidRootPart")
    if hrp then hrp.Anchored=true end
    local hum=model:FindFirstChildOfClass("Humanoid")
    if hum then hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None;hum.AutoRotate=false end
    model.Parent=Workspace
    model:PivotTo(CFrame.lookAt(Vector3.new(center.X,center.Y-size.Y/2+3,center.Z),Vector3.new(center.X,center.Y-size.Y/2+3,center.Z-10)))
    local cf,b=model:GetBoundingBox()
    model:PivotTo(model:GetPivot()+Vector3.new(0,(center.Y-size.Y/2)-(cf.Position.Y-b.Y/2)+.05,0))
    local head=model:FindFirstChild("Head")
    if not head then return end
    local tag=Instance.new("BillboardGui");tag.Name="VendorLabel";tag.Adornee=head;tag.Size=UDim2.fromOffset(140,66)
    tag.StudsOffsetWorldSpace=Vector3.new(0,2,0);tag.MaxDistance=22;tag.Parent=model
    for i,txt in ipairs({"LV. 1","NPC",spec.name=="Pocoes" and "ALQUIMISTA" or "FERREIRO"}) do
        local t=Instance.new("TextLabel");t.Name="TagLine"..i;t.BackgroundTransparency=1
        t.Position=UDim2.fromOffset(0,(i-1)*22);t.Size=UDim2.new(1,0,0,21)
        t.Text=txt;t.Font=Enum.Font.GothamBold;t.TextSize=i==2 and 14 or 11
        t.TextColor3=i==3 and spec.color or Color3.new(1,1,1)
        t.TextStrokeTransparency=.25;t.Parent=tag
    end
end
-- The original stall stays at its saved coordinates, keeping the creator editor intact.
local originalBounds,originalSize=stall:GetBoundingBox()
makeSign(shopSpecs[1],originalBounds.Position,originalSize)
for i=2,3 do
    local spec=shopSpecs[i]
    local clone=stall:Clone()
    clone.Name="AuraShop_"..spec.name
    for _,obj in ipairs(clone:GetDescendants()) do
        if obj:IsA("LuaSourceContainer") then obj:Destroy() end
    end
    clone.Parent=root
    local delta=Vector3.new(spec.position.X-22,0,spec.position.Z+14)
    clone:PivotTo(originalCF+delta)
    local center,size=clone:GetBoundingBox()
    -- Solid perimeter at the stall edges, not around the NPC.
    local floorY=center.Position.Y-size.Y/2
    local function wall(name,offset,w,d)
        local p=part(name,Vector3.new(w,13,d),CFrame.new(center.Position.X+offset.X,floorY+6.5,center.Position.Z+offset.Z),
            Color3.new(1,1,1),Enum.Material.SmoothPlastic)
        p.Transparency=1;p.CanQuery=false;p.CanTouch=false
    end
    wall(spec.name.."_Front",Vector3.new(0,0,-size.Z/2+.15),size.X,.45)
    wall(spec.name.."_Back",Vector3.new(0,0,size.Z/2-.15),size.X,.45)
    wall(spec.name.."_Left",Vector3.new(-size.X/2+.15,0,0),.45,size.Z)
    wall(spec.name.."_Right",Vector3.new(size.X/2-.15,0,0),.45,size.Z)
    makeSign(spec,center.Position,size)
    createVendor(spec,center.Position,size)
end
print("[AuraLobby] Spawn plaza and 3 themed shops ready; gallery moved outside lobby.")
