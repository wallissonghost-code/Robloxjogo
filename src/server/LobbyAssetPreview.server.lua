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
local target = origin + Vector3.new(22, 0, -14)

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

-- Invisible server-side collision enclosure around the vendor's standing area.
-- Keep it OUTSIDE the stall model so it never enters the 35-piece editor/catalog.
local vendorBounds, vendorSize = preview:GetBoundingBox()
local enclosure = Instance.new("Folder")
enclosure.Name = "LobbyVendorCollision"
enclosure.Parent = workspace
local width = math.min(5, math.max(3, vendorSize.X * 0.45))
local depth = math.min(4, math.max(2.5, vendorSize.Z * 0.40))
local wallHeight = 5
local wallThickness = 0.35
local floorY = vendorBounds.Position.Y - vendorSize.Y / 2
local cx, cz = vendorBounds.Position.X, vendorBounds.Position.Z
local function makeBarrier(name, sx, sz, x, z)
    local wall = Instance.new("Part")
    wall.Name = name
    wall.Size = Vector3.new(sx, wallHeight, sz)
    wall.Position = Vector3.new(x, floorY + wallHeight / 2, z)
    wall.Transparency = 1
    wall.Anchored = true
    wall.CanCollide = true
    wall.CanTouch = false
    wall.CanQuery = false
    wall.CastShadow = false
    wall.Parent = enclosure
end
makeBarrier("Front", width + wallThickness * 2, wallThickness, cx, cz - depth / 2)
makeBarrier("Back", width + wallThickness * 2, wallThickness, cx, cz + depth / 2)
makeBarrier("Left", wallThickness, depth, cx - width / 2, cz)
makeBarrier("Right", wallThickness, depth, cx + width / 2, cz)

-- The stall remains unchanged. A separate editor handles copying its existing wooden pieces.
print("[LobbyAssetPreview] Asset " .. ASSET_ID .. " placed near spawn.")
