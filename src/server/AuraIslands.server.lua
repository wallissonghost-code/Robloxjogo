-- Seven separated land islands with a real swimmable Terrain ocean.
-- Water asset 84295035151338 is inspected safely; Terrain water is the reliable fallback.
local Workspace=game:GetService("Workspace")
local Terrain=Workspace.Terrain
local InsertService=game:GetService("InsertService")
local base=Workspace:FindFirstChild("Baseplate")
if base and base:IsA("BasePart") then
    -- Keep a deep emergency floor; no visible continuous land between islands.
    base.Position=Vector3.new(0,-28,0)
    base.Size=Vector3.new(620,1,620)
    base.Transparency=1
end
local islands={
    {name="Lobby",x=0,z=0,r=65},
    {name="Norte",x=0,z=165,r=48},
    {name="Nordeste",x=160,z=130,r=48},
    {name="Sudeste",x=155,z=-130,r=48},
    {name="Sul",x=0,z=-150,r=57},
    {name="Sudoeste",x=-155,z=-130,r=48},
    {name="Noroeste",x=-160,z=130,r=48}
}
-- Clear only the terrain in the designed region, not the existing models.
Terrain:FillBlock(CFrame.new(0,-6,0),Vector3.new(620,42,620),Enum.Material.Air)
Terrain:FillBlock(CFrame.new(0,-12,0),Vector3.new(620,24,620),Enum.Material.Water)
local islandFolder=Instance.new("Folder")
islandFolder.Name="AuraIslands"
islandFolder.Parent=Workspace
for _,island in ipairs(islands) do
    Terrain:FillCylinder(CFrame.new(island.x,-8,island.z),13,island.r,Enum.Material.Rock)
    Terrain:FillCylinder(CFrame.new(island.x,-.7,island.z),1.4,island.r-2,Enum.Material.Grass)
    local marker=Instance.new("Vector3Value")
    marker.Name=island.name
    marker.Value=Vector3.new(island.x,0,island.z)
    marker:SetAttribute("Radius",island.r)
    marker.Parent=islandFolder
end
-- Personal altars use their original plot grid; preserve solid land underneath.
-- Small individual plot platforms prevent altar parts from falling into the sea.
for col=0,4 do
    for row=0,2 do
        local x,z=-180+col*82,90+row*75
        Terrain:FillCylinder(CFrame.new(x,-7.7,z),12,36,Enum.Material.Rock)
        Terrain:FillCylinder(CFrame.new(x,-.7,z),1.4,34,Enum.Material.Grass)
    end
end
-- The pre-existing inspection gallery sits on the southern island.
-- Optional water asset must not bring executable scripts or replace ocean geometry.
task.spawn(function()
    local ok,asset=pcall(function() return InsertService:LoadAsset(84295035151338) end)
    if not ok or not asset then
        warn("[AuraIslands] Water asset unavailable; Terrain ocean is active.")
        return
    end
    local count=0
    for _,obj in ipairs(asset:GetDescendants()) do
        if obj:IsA("BasePart") then count+=1 end
        if obj:IsA("LuaSourceContainer") then obj:Destroy() end
    end
    -- Unknown toolbox geometry is intentionally not inserted into gameplay.
    print("[AuraIslands] Water asset 84295035151338 inspected:",count,"parts; using Terrain water for stable swimming.")
    asset:Destroy()
end)
print("[AuraIslands] Seven islands, water and preserved altar plot land generated.")
