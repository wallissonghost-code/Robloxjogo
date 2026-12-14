-- Temporary lobby asset preview. Remove this script to remove the test asset.
local InsertService = game:GetService("InsertService")

local ASSET_ID = 100153971169388
local PREVIEW_NAME = "LobbyAssetPreview_" .. tostring(ASSET_ID)

if workspace:FindFirstChild(PREVIEW_NAME) then return end

local ok, container = pcall(function()
    return InsertService:LoadAsset(ASSET_ID)
end)
if not ok or not container then
    warn("[LobbyAssetPreview] Could not load asset " .. ASSET_ID .. ": " .. tostring(container))
    return
end

-- Imported Toolbox assets should not execute bundled scripts during a visual test.
for _, descendant in ipairs(container:GetDescendants()) do
    if descendant:IsA("LuaSourceContainer") then
        descendant:Destroy()
    end
end

local preview = Instance.new("Model")
preview.Name = PREVIEW_NAME

for _, child in ipairs(container:GetChildren()) do
    child.Parent = preview
end
container:Destroy()

if #preview:GetChildren() == 0 then
    warn("[LobbyAssetPreview] Asset is empty: " .. ASSET_ID)
    preview:Destroy()
    return
end

-- Finalized layout exported by the creator: preserve original IDs 51-75 and 92-99.
-- Prune the imported asset itself BEFORE exposing it to the editor. All other
-- BaseParts are actually destroyed, not hidden or left in the catalog.
local KEEP_ORIGINAL_IDS = {}
for i=51,75 do KEEP_ORIGINAL_IDS[i]=true end
for i=92,99 do KEEP_ORIGINAL_IDS[i]=true end
local parts={}
for _,obj in ipairs(preview:GetDescendants()) do
    if obj:IsA("BasePart") then table.insert(parts,obj) end
end
table.sort(parts,function(a,b)
    local pa,pb=a:GetFullName(),b:GetFullName()
    if pa~=pb then return pa<pb end
    local ca,cb=a.Position,b.Position
    if ca.X~=cb.X then return ca.X<cb.X end
    if ca.Y~=cb.Y then return ca.Y<cb.Y end
    if ca.Z~=cb.Z then return ca.Z<cb.Z end
    return tostring(a.Size)<tostring(b.Size)
end)
if #parts~=99 then
    warn("[LobbyAssetPreview] Expected 99 original parts, got "..#parts.."; refusing to prune to avoid damaging a changed asset.")
else
    for i,obj in ipairs(parts) do
        if not KEEP_ORIGINAL_IDS[i] then obj:Destroy() end
    end
    print("[LobbyAssetPreview] Finalized stall: kept 33 parts, deleted 66 original parts.")
end

preview.Parent = workspace

local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation")
local origin = spawn and spawn.Position or Vector3.new(0, 0, 0)
local target = origin + Vector3.new(-32, 0, -34)

local boundsOk, boundsCf, boundsSize = pcall(function()
    local cf, size = preview:GetBoundingBox()
    return cf, size
end)
if not boundsOk then
    warn("[LobbyAssetPreview] Loaded asset has no placeable geometry.")
    preview:Destroy()
    return
end

-- Place the lowest part on the baseplate without blocking the spawn.
local groundY = origin.Y - (spawn and spawn.Size.Y / 2 or 0)
local targetCenter = Vector3.new(target.X, groundY + boundsSize.Y / 2, target.Z)
preview:PivotTo(CFrame.new(targetCenter) * (boundsCf - boundsCf.Position))


-- Bake the two creator-positioned boards into the finalized 33-part model.
-- The export uses positions after placement; each copy keeps its source's
-- orientation and size, translated in world-space Z by the measured offset.
-- Source 14 -> copy 34 (+8 Z); source 15 -> copy 35 (+9 Z).
if #parts==99 then
    local remaining={}
    for _,obj in ipairs(preview:GetDescendants()) do
        if obj:IsA("BasePart") then table.insert(remaining,obj) end
    end
    table.sort(remaining,function(a,b)
        local pa,pb=a:GetFullName(),b:GetFullName()
        if pa~=pb then return pa<pb end
        local ca,cb=a.Position,b.Position
        if ca.X~=cb.X then return ca.X<cb.X end
        if ca.Y~=cb.Y then return ca.Y<cb.Y end
        if ca.Z~=cb.Z then return ca.Z<cb.Z end
        return tostring(a.Size)<tostring(b.Size)
    end)
    if #remaining==33 then
        for _,spec in ipairs({{source=14,z=8},{source=15,z=9}}) do
            local source=remaining[spec.source]
            local board=source:Clone()
            board.CFrame=source.CFrame+Vector3.new(0,0,spec.z)
            board.Parent=source.Parent
        end
        print("[LobbyAssetPreview] Baked two copied boards; 35 total parts.")
    else
        warn("[LobbyAssetPreview] Expected 33 parts before adding boards; skipped.")
    end
end

-- Turn the entire finished stall toward the central spawn (+Z).
-- Rotate after baking the two creator boards, so their layout is preserved.
local facingPivot = preview:GetPivot()
preview:PivotTo(CFrame.new(facingPivot.Position) * CFrame.Angles(0, math.pi, 0) * (facingPivot - facingPivot.Position))

-- Block the STALL PERIMETER, not the NPC. The invisible panels sit at
-- the outer edges of the wooden stall and stop players entering from
-- any side or jumping over the counter.
local stallBounds, stallSize = preview:GetBoundingBox()
local boundary = Instance.new("Folder")
boundary.Name = "LobbyStallPerimeter"
boundary.Parent = workspace
local floorY = stallBounds.Position.Y - stallSize.Y / 2
local cx, cz = stallBounds.Position.X, stallBounds.Position.Z
local halfX = stallSize.X * 0.5 - 0.15
local halfZ = stallSize.Z * 0.5 - 0.15
local thickness = 0.45
local function perimeterPanel(name, x, z, width, depth)
    local panel = Instance.new("Part")
    panel.Name = name
    panel.Anchored = true
    panel.Transparency = 1
    panel.CanCollide = true
    panel.CanTouch = false
    panel.CanQuery = false
    panel.CastShadow = false
    panel.Size = Vector3.new(width, 14, depth)
    panel.Position = Vector3.new(x, floorY + 7, z)
    panel.Parent = boundary
end
perimeterPanel("FrontEntranceBlock", cx, cz-halfZ, stallSize.X, thickness)
perimeterPanel("RearEntranceBlock", cx, cz+halfZ, stallSize.X, thickness)
perimeterPanel("LeftEntranceBlock", cx-halfX, cz, thickness, stallSize.Z)
perimeterPanel("RightEntranceBlock", cx+halfX, cz, thickness, stallSize.Z)

-- Server-created vendor is present as soon as the stall loads.
-- The client may change its appearance to a random friend's avatar later.
local Players = game:GetService("Players")
local npc = Instance.new("Model")
npc.Name = "LobbyStallVendor"
local humanoid = Instance.new("Humanoid")
humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
humanoid.Parent = npc
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Transparency = 1
root.Anchored = true
root.CanCollide = false
root.Parent = npc
npc.PrimaryPart = root
local created, rig = pcall(function()
    return Players:CreateHumanoidModelFromDescription(
        Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15
    )
end)
if created and rig then
    npc:Destroy()
    npc = rig
    npc.Name = "LobbyStallVendor"
    humanoid = npc:FindFirstChildOfClass("Humanoid")
    root = npc:FindFirstChild("HumanoidRootPart")
end
if root then root.Anchored = true end
for _,part in ipairs(npc:GetDescendants()) do
    if part:IsA("BasePart") then
        part.CanCollide = false
        part.CanTouch = false
    end
end
npc.Parent = workspace
local vendorPos = Vector3.new(cx, floorY + 3, cz)
npc:PivotTo(CFrame.lookAt(vendorPos, vendorPos + Vector3.new(0,0,1)))
local cf, dimensions = npc:GetBoundingBox()
local feet = cf.Position.Y - dimensions.Y/2
npc:PivotTo(npc:GetPivot() + Vector3.new(0, floorY - feet + 0.05, 0))

-- The stall remains unchanged. A separate editor handles copying its existing wooden pieces.
print("[LobbyAssetPreview] Asset " .. ASSET_ID .. " placed near spawn.")
