-- Strawberry Cream Cloudlight Sky (Roblox Creator Store asset 112182890716234).
-- Install only a Sky instance from the asset; never execute third-party scripts.
local InsertService = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")
local ASSET_ID = 112182890716234

local ok, asset = pcall(function()
    return InsertService:LoadAsset(ASSET_ID)
end)
if not ok or not asset then
    warn("[AuraSky] Could not load Strawberry Cream Cloudlight Sky:", asset)
    return
end

local sky = asset:IsA("Sky") and asset or asset:FindFirstChildWhichIsA("Sky", true)
if not sky then
    warn("[AuraSky] Asset did not contain a Sky instance; keeping existing sky.")
    asset:Destroy()
    return
end

local newSky = sky:Clone()
newSky.Name = "StrawberryCreamCloudlightSky"
for _, old in ipairs(Lighting:GetChildren()) do
    if old:IsA("Sky") then old:Destroy() end
end
newSky.Parent = Lighting
asset:Destroy()
print("[AuraSky] Strawberry Cream Cloudlight Sky installed.")
