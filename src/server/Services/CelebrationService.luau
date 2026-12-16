--[[
	CelebrationService
	==================
	The fun bits around winning and losing, all built from plain parts and
	particle emitters (no uploaded assets needed):

	  crown(player)        puts an original Tumble Royale crown on the
	                       champion's head; it stays (and comes back after a
	                       respawn) until clearCrowns() at the next match
	  clearCrowns()        removes every crown
	  confetti(cframe, t)  confetti fountain at a spot for t seconds
	  poof(player)         a burst of puffs where a knocked-out player was,
	                       shown just before they are moved to the lobby
	  qualifyBurst(player) burst in the player's equipped "qualify burst" colours

	Sounds are not included yet: they need uploaded audio (see
	docs/05-known-issues.md).
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Contestants = require(script.Parent.Parent.Match.Contestants)

local CelebrationService = {}

local Attr = MatchState.Attr

local GOLD = Color3.fromRGB(255, 205, 70)
local GEM_COLORS = {
	Color3.fromRGB(255, 90, 140),
	Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(140, 240, 160),
}
local CONFETTI_COLORS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 200)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 215, 90)),
	ColorSequenceKeypoint.new(0.66, Color3.fromRGB(120, 220, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 110, 255)),
})

local function decorPart(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

-- A chunky cartoon crown: a gold band, five rounded points with gems.
local function buildCrown(head: BasePart): Model
	local crown = Instance.new("Model")
	crown.Name = "TumbleCrown"
	local top = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.35, 0)
	local band = decorPart(crown, {
		Name = "Band",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.7, 1.9, 1.9),
		CFrame = top * CFrame.Angles(0, 0, math.rad(90)),
		Color = GOLD,
		Material = Enum.Material.Neon,
	})
	weld(head, band)
	for i = 0, 4 do
		local angle = i / 5 * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * 0.8, 0.65, math.sin(angle) * 0.8)
		local point = decorPart(crown, {
			Name = "Point",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.55, 0.55, 0.55),
			CFrame = top * CFrame.new(offset),
			Color = GOLD,
		})
		weld(band, point)
		local gem = decorPart(crown, {
			Name = "Gem",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.35, 0.35, 0.35),
			CFrame = top * CFrame.new(math.cos(angle) * 0.95, 0, math.sin(angle) * 0.95),
			Color = GEM_COLORS[i % #GEM_COLORS + 1],
			Material = Enum.Material.Neon,
		})
		weld(band, gem)
	end
	crown.PrimaryPart = band
	crown.Parent = head.Parent
	return crown
end

local function attachCrown(character: Model)
	local head = character:WaitForChild("Head", 5) :: BasePart?
	if not head or character:FindFirstChild("TumbleCrown") then
		return
	end
	buildCrown(head)
end

function CelebrationService.crown(player: Player)
	player:SetAttribute(Attr.Crowned, true)
	-- The saved crown count is ProgressionService's job (Crowns attribute).
	if player.Character then
		task.spawn(attachCrown, player.Character)
	end
end

function CelebrationService.clearCrowns()
	for _, player in Contestants.all() do
		if player:GetAttribute(Attr.Crowned) then
			player:SetAttribute(Attr.Crowned, false)
			local crown = player.Character and player.Character:FindFirstChild("TumbleCrown")
			if crown then
				crown:Destroy()
			end
		end
	end
end

-- Emitter on an invisible anchored part.
local function emitterAt(cframe: CFrame, size: Vector3): (BasePart, ParticleEmitter)
	local holder = Instance.new("Part")
	holder.Name = "FxHolder"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = size
	holder.CFrame = cframe
	holder.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Parent = holder
	return holder, emitter
end

function CelebrationService.confetti(cframe: CFrame, duration: number)
	local holder, e = emitterAt(cframe * CFrame.new(0, 14, 0), Vector3.new(16, 1, 16))
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Color = CONFETTI_COLORS
	e.Size = NumberSequence.new(0.45)
	e.Lifetime = NumberRange.new(3, 4.5)
	e.Rate = 70
	e.Speed = NumberRange.new(2, 6)
	e.SpreadAngle = Vector2.new(40, 40)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Acceleration = Vector3.new(0, -6, 0)
	e.Drag = 1
	e.LightEmission = 0.3
	e:Emit(80)
	task.delay(duration, function()
		e.Enabled = false
	end)
	Debris:AddItem(holder, duration + 5)
end

function CelebrationService.poof(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local holder, e = emitterAt(CFrame.new(root.Position), Vector3.new(2, 2, 2))
	e.Enabled = false
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 196, 255))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.5),
		NumberSequenceKeypoint.new(1, 3.5),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(8, 14)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 4
	e:Emit(24)
	Debris:AddItem(holder, 2)
end

function CelebrationService.qualifyBurst(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local id = player:GetAttribute(Attr.VictoryStyle)
	local item = if type(id) == "string" then Cosmetics.get(id) else nil
	local colors = (item and item.colors) or { Color3.fromRGB(255, 255, 255) }
	local holder, e = emitterAt(CFrame.new(root.Position + Vector3.new(0, 1.5, 0)), Vector3.new(2, 2, 2))
	e.Enabled = false
	if #colors == 1 then
		e.Color = ColorSequence.new(colors[1])
	else
		local keys = {}
		for i, color in colors do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color))
		end
		e.Color = ColorSequence.new(keys)
	end
	local big = item ~= nil and (item.rarity == "Epic" or item.rarity == "Legendary")
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if big then 1.2 else 0.9),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.8, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(14, 24)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -30, 0)
	e.LightEmission = if big then 0.6 else 0.2
	e:Emit(if big then 60 else 36)
	Debris:AddItem(holder, 3)
end

function CelebrationService.init() end

function CelebrationService.start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			if player:GetAttribute(Attr.Crowned) then
				attachCrown(character)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return CelebrationService
