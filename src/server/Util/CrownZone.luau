--[[
	CrownZone
	=========
	Builds the glowing crown circle that Crown mode moves around a map
	(GameModes/Crown.luau): a flat ring on the ground, a faint column of
	light and a crown floating above it.

	Nothing in it collides, touches or blocks raycasts, so the mode can
	move it with PivotTo. Every part gets a `BaseTransparency` attribute so
	the mode can flash it before a hop.

	Usage (in a Crown map's build function):
	    CrownZone.build(model, origin + firstSpot, radius, colour)
]]

local Build = require(script.Parent.Build)

local DEFAULT_GOLD = Color3.fromRGB(255, 205, 60)
local JEWEL = Color3.fromRGB(255, 120, 160)

local CrownZone = {}

-- Builds a Model named "CrownZone" (PrimaryPart = the ring) centred on
-- `center` (ground level) and parents it to `parent`.
function CrownZone.build(parent: Instance, center: Vector3, radius: number, color: Color3?): Model
	local gold = color or DEFAULT_GOLD
	local zone = Instance.new("Model")
	zone.Name = "CrownZone"
	local upright = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis -> Y
	local function ghost(props)
		props.CanCollide = false
		props.CanTouch = false
		props.CanQuery = false
		props.CastShadow = false
		props.Material = Enum.Material.Neon
		props.Color = props.Color or gold
		props.Attributes = { BaseTransparency = props.Transparency }
		return Build.part(zone, props)
	end
	local ring = ghost({
		Name = "Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, radius * 2, radius * 2),
		CFrame = CFrame.new(center) * upright,
		Transparency = 0.35,
	})
	ghost({
		Name = "Beam",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(36, radius * 2, radius * 2),
		CFrame = CFrame.new(center + Vector3.new(0, 18, 0)) * upright,
		Transparency = 0.9,
	})
	-- Floating crown: a band and five jewels.
	local crownAt = center + Vector3.new(0, 13, 0)
	ghost({
		Name = "CrownBand",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.4, 4, 4),
		CFrame = CFrame.new(crownAt) * upright,
		Transparency = 0,
	})
	for i = 1, 5 do
		local a = math.rad(i * 72)
		ghost({
			Name = "CrownPoint",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.9, 0.9, 0.9),
			Position = crownAt + Vector3.new(math.cos(a) * 1.7, 1.2, math.sin(a) * 1.7),
			Color = JEWEL,
			Transparency = 0,
		})
	end
	zone.PrimaryPart = ring
	zone.Parent = parent
	return zone
end

return CrownZone
