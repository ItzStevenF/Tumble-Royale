--[[
	Build
	=====
	Small helpers for building geometry in code (lobby, test arena, maps).
	Keeps map builder files short and readable:

		local Build = require(script.Parent.Parent.Util.Build)
		local p = Build.part(parent, {
			Name = "Ramp",
			Size = Vector3.new(20, 2, 30),
			CFrame = CFrame.new(origin + Vector3.new(0, 4, 50)) * CFrame.Angles(math.rad(-12), 0, 0),
			Color = Build.Colors.floor,
			Tags = { "Slippery" },
			Attributes = { Friction = 0.05 },
		})

	Every part is Anchored, SmoothPlastic and smooth-surfaced unless the
	props say otherwise. Tags are added last, after the part has its final
	attributes and parent, so tag-driven systems see the finished part.
]]

local Build = {}

-- Tumble Royale palette: soft, saturated, readable. Hazards are warm,
-- safe floors are light/cool, interactive things are bright.
Build.Colors = {
	floor = Color3.fromRGB(236, 232, 255),
	floorAlt = Color3.fromRGB(205, 196, 255),
	edge = Color3.fromRGB(122, 92, 255),
	ice = Color3.fromRGB(170, 230, 255),
	conveyor = Color3.fromRGB(60, 60, 80),
	bounce = Color3.fromRGB(255, 120, 200),
	wind = Color3.fromRGB(150, 255, 230),
	hazard = Color3.fromRGB(255, 90, 40),
	slime = Color3.fromRGB(120, 255, 90),
	spinner = Color3.fromRGB(255, 200, 60),
	bumper = Color3.fromRGB(255, 80, 110),
	platform = Color3.fromRGB(110, 220, 140),
	finish = Color3.fromRGB(255, 215, 90),
	sign = Color3.fromRGB(40, 30, 80),
	white = Color3.fromRGB(255, 255, 255),
	sky = Color3.fromRGB(120, 200, 255),
	mint = Color3.fromRGB(140, 240, 200),
	peach = Color3.fromRGB(255, 190, 150),
	grape = Color3.fromRGB(160, 110, 255),
}

local SKIP = { ClassName = true, Tags = true, Attributes = true, Parent = true, Shape = true }

function Build.part(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	-- Shape first: table order is not fixed, and setting a shape after the
	-- size could change the size.
	if props.Shape then
		(p :: any).Shape = props.Shape
	end
	for key, value in props do
		if not SKIP[key] then
			(p :: any)[key] = value
		end
	end
	if props.Attributes then
		for name, value in props.Attributes do
			p:SetAttribute(name, value)
		end
	end
	p.Parent = parent
	if props.Tags then
		for _, tag in props.Tags do
			p:AddTag(tag)
		end
	end
	return p
end

-- A flat box whose TOP is at `center.Y + size.Y / 2`.
function Build.box(parent: Instance, name: string, center: Vector3, size: Vector3, color: Color3?): BasePart
	return Build.part(parent, {
		Name = name,
		Size = size,
		Position = center,
		Color = color or Build.Colors.floor,
	})
end

-- A cylinder lying flat (like a round platform / pad). `height` is its
-- thickness; Roblox cylinders run along X, so it is rotated 90 degrees.
function Build.disc(parent: Instance, name: string, center: Vector3, diameter: number, height: number, color: Color3?): BasePart
	return Build.part(parent, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color or Build.Colors.floor,
	})
end

-- An invisible, non-colliding trigger volume (checkpoints, finish lines).
-- Uses the Default collision group so Touched / overlap queries still work.
function Build.zone(parent: Instance, name: string, cframe: CFrame, size: Vector3, tags: { string }?, attributes: { [string]: any }?): BasePart
	return Build.part(parent, {
		Name = name,
		Size = size,
		CFrame = cframe,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = true,
		Tags = tags,
		Attributes = attributes,
	})
end

-- A billboard sign at `position`, facing the point `lookAt`.
function Build.sign(parent: Instance, text: string, position: Vector3, lookAt: Vector3, size: Vector2?): BasePart
	local s = size or Vector2.new(16, 5)
	local post = Build.part(parent, {
		Name = "Sign",
		Size = Vector3.new(s.X, s.Y, 0.6),
		CFrame = CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z)),
		Color = Build.Colors.sign,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	local gui = Instance.new("SurfaceGui")
	-- Front is the face the part's LookVector points out of, i.e. toward `lookAt`.
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = post
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
	return post
end

-- A folder of invisible spawn markers laid out in a grid around `center`,
-- all facing `forward`. MapLoader reads the folder named "Spawns".
function Build.spawnGrid(parent: Instance, center: Vector3, forward: Vector3, count: number, spacing: number): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Spawns"
	local cols = math.ceil(math.sqrt(count))
	local rows = math.ceil(count / cols)
	local look = Vector3.new(forward.X, 0, forward.Z).Unit
	local right = look:Cross(Vector3.yAxis)
	local i = 0
	for row = 1, rows do
		for col = 1, cols do
			i += 1
			if i > count then
				break
			end
			local offset = right * ((col - (cols + 1) / 2) * spacing) - look * ((row - 1) * spacing)
			local marker = Instance.new("Part")
			marker.Name = string.format("Spawn%02d", i)
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanQuery = false
			marker.CanTouch = false
			marker.Transparency = 1
			marker.Size = Vector3.new(2, 1, 2)
			marker.CFrame = CFrame.lookAlong(center + offset, look)
			marker.Parent = folder
		end
	end
	folder.Parent = parent
	return folder
end

-- A "Spawns" folder with `count` markers in a ring around `center`, all
-- facing the middle (arenas like Jump Frenzy).
function Build.spawnRing(parent: Instance, center: Vector3, radius: number, count: number): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Spawns"
	for i = 1, count do
		local angle = (i - 1) / count * math.pi * 2
		local position = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local marker = Instance.new("Part")
		marker.Name = string.format("Spawn%02d", i)
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
		marker.Transparency = 1
		marker.Size = Vector3.new(2, 1, 2)
		marker.CFrame = CFrame.lookAt(position, Vector3.new(center.X, position.Y, center.Z))
		marker.Parent = folder
	end
	folder.Parent = parent
	return folder
end

return Build
