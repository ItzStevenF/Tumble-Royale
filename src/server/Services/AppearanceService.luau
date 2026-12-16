--[[
	AppearanceService
	=================
	Dresses every character in their equipped Tumble Royale cosmetics
	(see Shared/Cosmetics):

	  Color / Accent  body and limb colours, set straight on the parts
	  Hat             a hat built from parts, welded to the head
	                  (hidden while the player wears the champion crown)
	  Trail           a Trail between two attachments on the root
	  Victory         stored as the VictoryStyle attribute; the burst
	                  itself is CelebrationService.qualifyBurst

	With Config.Appearance.UniformLook on (default), Roblox avatar
	accessories and clothing are removed so everyone is a colourful
	Tumble Royale runner and hats don't clash.

	Every hat is original and made of simple shapes. To add one: add an
	item with a new `style` in Cosmetics, and a builder in HAT_BUILDERS.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local MatchState = require(ReplicatedStorage.Shared.MatchState)

local DataService = require(script.Parent.DataService)

local AppearanceService = {}

local Attr = MatchState.Attr

local BODY_PARTS = { Head = true, Torso = true, UpperTorso = true, LowerTorso = true }
local REMOVE_CLASSES = { Accessory = true, Shirt = true, Pants = true, ShirtGraphic = true, BodyColors = true }

local lastApplied: { [Player]: string } = {}

--------------------------------------------------------------------------
-- Hat building helpers (all sizes in studs, relative to the head top)
--------------------------------------------------------------------------

local function piece(model: Model, head: BasePart, shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = head.CFrame * CFrame.new(0, head.Size.Y / 2, 0) * offset
	p.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = p
	weld.Parent = p
	return p
end

-- A vertical cylinder (Roblox cylinders lie along X, so turn them up).
local function disc(model: Model, head: BasePart, height: number, diameter: number, y: number, color: Color3, material: Enum.Material?): BasePart
	return piece(
		model,
		head,
		Enum.PartType.Cylinder,
		Vector3.new(height, diameter, diameter),
		CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material
	)
end

local function ball(model: Model, head: BasePart, diameter: number, offset: Vector3, color: Color3, material: Enum.Material?): BasePart
	return piece(model, head, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(offset), color, material)
end

local WHITE = Color3.fromRGB(250, 250, 250)

local HAT_BUILDERS: { [string]: (Model, BasePart, Color3) -> () } = {
	party = function(m, h, c)
		-- A stepped cone with a pom-pom.
		for i = 0, 4 do
			disc(m, h, 0.36, 1.5 - i * 0.28, 0.18 + i * 0.34, if i % 2 == 0 then c else WHITE)
		end
		ball(m, h, 0.45, Vector3.new(0, 1.95, 0), Color3.fromRGB(255, 230, 90))
	end,
	beanie = function(m, h, c)
		ball(m, h, 1.55, Vector3.new(0, 0.05, 0), c, Enum.Material.Fabric)
		disc(m, h, 0.3, 1.62, -0.05, WHITE, Enum.Material.Fabric)
		ball(m, h, 0.5, Vector3.new(0, 0.85, 0), WHITE, Enum.Material.Fabric)
	end,
	sprout = function(m, h, c)
		disc(m, h, 0.7, 0.14, 0.35, Color3.fromRGB(90, 160, 70))
		piece(m, h, Enum.PartType.Ball, Vector3.new(0.7, 0.18, 0.4), CFrame.new(0.3, 0.75, 0) * CFrame.Angles(0, 0, math.rad(20)), c)
		piece(m, h, Enum.PartType.Ball, Vector3.new(0.7, 0.18, 0.4), CFrame.new(-0.3, 0.75, 0) * CFrame.Angles(0, 0, math.rad(-20)), c)
	end,
	roadcone = function(m, h, c)
		piece(m, h, Enum.PartType.Block, Vector3.new(1.5, 0.15, 1.5), CFrame.new(0, 0.08, 0), c)
		for i = 0, 3 do
			disc(m, h, 0.4, 1.05 - i * 0.22, 0.35 + i * 0.38, if i == 2 then WHITE else c)
		end
	end,
	antenna = function(m, h, c)
		for _, side in { -1, 1 } do
			piece(
				m,
				h,
				Enum.PartType.Cylinder,
				Vector3.new(1.1, 0.1, 0.1),
				CFrame.new(side * 0.3, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90 - side * 20)),
				c
			)
			ball(m, h, 0.32, Vector3.new(side * 0.5, 1.0, 0), Color3.fromRGB(255, 220, 90), Enum.Material.Neon)
		end
	end,
	chef = function(m, h, c)
		disc(m, h, 0.6, 1.4, 0.25, c)
		ball(m, h, 1.5, Vector3.new(0, 0.95, 0), c)
		ball(m, h, 0.9, Vector3.new(0.45, 0.85, 0), c)
		ball(m, h, 0.9, Vector3.new(-0.45, 0.85, 0), c)
	end,
	propeller = function(m, h, c)
		ball(m, h, 1.5, Vector3.new(0, 0.0, 0), c)
		piece(m, h, Enum.PartType.Block, Vector3.new(0.8, 0.08, 0.5), CFrame.new(0, 0.05, -0.75), c)
		disc(m, h, 0.3, 0.16, 0.85, Color3.fromRGB(80, 80, 90))
		piece(m, h, Enum.PartType.Block, Vector3.new(1.8, 0.06, 0.3), CFrame.new(0, 1.02, 0), Color3.fromRGB(255, 90, 90))
		piece(m, h, Enum.PartType.Block, Vector3.new(0.3, 0.06, 1.8), CFrame.new(0, 1.02, 0), Color3.fromRGB(90, 160, 255))
	end,
	halo = function(m, h, c)
		local count = 12
		for i = 1, count do
			local a = (i / count) * math.pi * 2
			ball(m, h, 0.28, Vector3.new(math.cos(a) * 0.7, 0.8, math.sin(a) * 0.7), c, Enum.Material.Neon)
		end
	end,
	-- Phase 9 collections ---------------------------------------------------
	cupcake = function(m, h, c)
		-- Paper case, swirl of frosting, a cherry and a few sprinkles.
		disc(m, h, 0.5, 1.45, 0.25, Color3.fromRGB(150, 200, 255))
		ball(m, h, 1.55, Vector3.new(0, 0.7, 0), c)
		ball(m, h, 0.95, Vector3.new(0, 1.2, 0), c)
		ball(m, h, 0.42, Vector3.new(0, 1.7, 0), Color3.fromRGB(220, 30, 60))
		for i, color in { Color3.fromRGB(255, 230, 90), Color3.fromRGB(120, 220, 255), Color3.fromRGB(150, 240, 140) } do
			local a = i * 2.1
			ball(m, h, 0.16, Vector3.new(math.cos(a) * 0.55, 1.05, math.sin(a) * 0.55), color)
		end
	end,
	snackstack = function(m, h, c)
		-- A stacked sandwich: bun, leaf, filling, cheese slice (item colour), bun.
		local bun = Color3.fromRGB(220, 160, 80)
		disc(m, h, 0.3, 1.55, 0.18, bun)
		disc(m, h, 0.14, 1.7, 0.4, Color3.fromRGB(110, 200, 80))
		disc(m, h, 0.3, 1.55, 0.6, Color3.fromRGB(120, 70, 45))
		piece(m, h, Enum.PartType.Block, Vector3.new(1.55, 0.1, 1.55), CFrame.new(0, 0.8, 0) * CFrame.Angles(0, math.rad(45), 0), c)
		piece(m, h, Enum.PartType.Ball, Vector3.new(1.6, 0.8, 1.6), CFrame.new(0, 1.05, 0), bun)
	end,
	visor = function(m, h, c)
		-- A band round the head with a brim at the front.
		disc(m, h, 0.28, 1.55, 0.3, c)
		piece(m, h, Enum.PartType.Block, Vector3.new(1.3, 0.08, 0.75), CFrame.new(0, 0.2, -0.95) * CFrame.Angles(math.rad(-12), 0, 0), c)
		disc(m, h, 0.3, 1.5, 0.3, WHITE)
	end,
	pennant = function(m, h, c)
		-- A round cap with a little flag on a pole.
		ball(m, h, 1.5, Vector3.new(0, 0, 0), c)
		piece(m, h, Enum.PartType.Block, Vector3.new(0.8, 0.08, 0.5), CFrame.new(0, 0.05, -0.75), c)
		piece(m, h, Enum.PartType.Cylinder, Vector3.new(1.3, 0.08, 0.08), CFrame.new(0.35, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)), WHITE)
		piece(m, h, Enum.PartType.Wedge, Vector3.new(0.06, 0.45, 0.8), CFrame.new(0.35, 1.65, -0.42), Color3.fromRGB(255, 205, 60))
	end,
	tophat = function(m, h, c)
		disc(m, h, 0.12, 1.9, 0.08, c)
		disc(m, h, 1.3, 1.2, 0.8, c)
		disc(m, h, 0.22, 1.24, 0.3, Color3.fromRGB(200, 40, 70))
	end,
}

--------------------------------------------------------------------------

local function equippedItem(data: { [string]: any }, category: string): Cosmetics.Item?
	local id = data.equipped[category]
	return if type(id) == "string" then Cosmetics.get(id) else nil
end

local function stripAvatar(character: Model)
	if not Config.Appearance.UniformLook then
		return
	end
	for _, child in character:GetChildren() do
		if REMOVE_CLASSES[child.ClassName] then
			child:Destroy()
		end
	end
end

local function applyColors(character: Model, data: { [string]: any })
	local body = equippedItem(data, "Color")
	local accent = equippedItem(data, "Accent")
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local item = if BODY_PARTS[part.Name] then body else accent
			if item and item.color then
				part.Color = item.color
			end
		end
	end
end

local function applyHat(player: Player, character: Model, data: { [string]: any })
	local old = character:FindFirstChild("TumbleHat")
	if old then
		old:Destroy()
	end
	if player:GetAttribute(Attr.Crowned) then
		return -- the champion crown takes the head
	end
	local item = equippedItem(data, "Hat")
	local builder = item and item.style and HAT_BUILDERS[item.style]
	local head = character:FindFirstChild("Head") :: BasePart?
	if not (item and builder and head) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "TumbleHat"
	builder(model, head, item.color or WHITE)
	model.Parent = character
end

local function applyTrail(character: Model, data: { [string]: any })
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	for _, name in { "TumbleTrail", "TumbleTrailTop", "TumbleTrailBottom" } do
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local item = equippedItem(data, "Trail")
	if not (item and item.colors and #item.colors > 0) then
		return
	end
	local top = Instance.new("Attachment")
	top.Name = "TumbleTrailTop"
	top.Position = Vector3.new(0, 0.7, 0.4)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "TumbleTrailBottom"
	bottom.Position = Vector3.new(0, -0.9, 0.4)
	bottom.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "TumbleTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	local colors = item.colors :: { Color3 }
	if #colors == 1 then
		trail.Color = ColorSequence.new(colors[1])
	else
		local keys = {}
		for i, color in colors do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color))
		end
		trail.Color = ColorSequence.new(keys)
	end
	trail.Lifetime = 0.35
	trail.MinLength = 0.2
	trail.LightEmission = 0.4
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.FaceCamera = true
	trail.Parent = root
end

local function equippedKey(data: { [string]: any }): string
	local parts = {}
	for _, category in Cosmetics.Categories do
		table.insert(parts, tostring(data.equipped[category]))
	end
	return table.concat(parts, "|")
end

-- Dress the player's current character. Safe to call any time.
function AppearanceService.apply(player: Player)
	local data = DataService.get(player)
	local character = player.Character
	if not (data and character) then
		return
	end
	stripAvatar(character)
	applyColors(character, data)
	applyHat(player, character, data)
	applyTrail(character, data)
	local victory = data.equipped.Victory
	player:SetAttribute(Attr.VictoryStyle, victory)
	lastApplied[player] = equippedKey(data)
end

-- Dress any contestant from a { equipped = {...} } table. Bots use this
-- (they have no saved data); `who` only needs Get/SetAttribute.
function AppearanceService.dressWith(who: any, character: Model, data: { [string]: any })
	stripAvatar(character)
	applyColors(character, data)
	applyHat(who, character, data)
	applyTrail(character, data)
	who:SetAttribute(Attr.VictoryStyle, data.equipped.Victory)
end

local function watchCharacter(player: Player, character: Model)
	-- Roblox adds avatar items over a moment; strip late arrivals too.
	character.ChildAdded:Connect(function(child)
		if Config.Appearance.UniformLook and REMOVE_CLASSES[child.ClassName] then
			task.defer(function()
				if child.Parent then
					child:Destroy()
				end
			end)
		end
	end)
	character:WaitForChild("Head", 10)
	character:WaitForChild("HumanoidRootPart", 10)
	AppearanceService.apply(player)
end

function AppearanceService.init()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			watchCharacter(player, character)
		end)
		player.CharacterAppearanceLoaded:Connect(function()
			AppearanceService.apply(player)
		end)
		player:GetAttributeChangedSignal(Attr.Crowned):Connect(function()
			AppearanceService.apply(player)
		end)
		if player.Character then
			task.spawn(watchCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	DataService.Loaded:Connect(function(player)
		AppearanceService.apply(player)
	end)
	DataService.Changed:Connect(function(player, data)
		if lastApplied[player] ~= equippedKey(data) then
			AppearanceService.apply(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastApplied[player] = nil
	end)
end

return AppearanceService
