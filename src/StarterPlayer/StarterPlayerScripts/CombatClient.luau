--!strict
-- CombatClient.luau
-- Handles player combat input, procedural sword animations, 3D slash arcs,
-- hit sparks, floating damage text, screen shake, FOV kicks, and safe built-in sounds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponBuilder = require(Shared:WaitForChild("WeaponBuilder"))
local HudController = require(script.Parent:WaitForChild("HudController"))

local remotesFolder = ReplicatedStorage:WaitForChild("BladeArenaRemotes")
local combatActionEvent = remotesFolder:WaitForChild("CombatAction") :: RemoteEvent
local combatFxEvent = remotesFolder:WaitForChild("CombatFX") :: RemoteEvent
local hudStateEvent = remotesFolder:WaitForChild("HudState") :: RemoteEvent

local localPlayer = Players.LocalPlayer
local camera = workspace.CurrentCamera

local isHoldingBlock = false
local shakePower = 0
local baseFov = 70

-- Safe built-in client sound helper (never fails or spams warnings)
local function playLocalSound(soundPath: string, position: Vector3?, volume: number?, speed: number?)
	pcall(function()
		local sound = Instance.new("Sound")
		sound.SoundId = soundPath
		sound.Volume = volume or 0.45
		sound.PlaybackSpeed = speed or 1
		if position then
			local att = Instance.new("Part")
			att.Anchored = true
			att.CanCollide = false
			att.CanQuery = false
			att.Transparency = 1
			att.Size = Vector3.new(0.2, 0.2, 0.2)
			att.Position = position
			att.Parent = workspace
			sound.Parent = att
			Debris:AddItem(att, 1.8)
		else
			sound.Parent = camera
			Debris:AddItem(sound, 1.8)
		end
		sound:Play()
	end)
end

-- Screen shake + FOV recovery
RunService.RenderStepped:Connect(function(dt: number)
	if camera and shakePower > 0.01 then
		local rx = (math.random() - 0.5) * 2 * shakePower
		local ry = (math.random() - 0.5) * 2 * shakePower
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(rx), math.rad(ry), 0)
		shakePower = math.max(0, shakePower - dt * 9)
	end
end)

local function kickFov(targetFov: number, duration: number)
	if not camera then
		return
	end
	local t1 = TweenService:Create(camera, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = targetFov,
	})
	t1:Play()
	task.delay(duration, function()
		TweenService:Create(camera, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = baseFov,
		}):Play()
	end)
end

-- Compute dash direction from camera-relative movement vector
local function getDashDirection(): Vector3
	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and hum.MoveDirection.Magnitude > 0.1 then
		return hum.MoveDirection.Unit
	end
	if root then
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.05 then
			return flat.Unit
		end
	end
	return Vector3.new(0, 0, -1)
end

-- Initialize HUD and bind callbacks
local hud = HudController.Create({
	OnLight = function()
		combatActionEvent:FireServer("Light")
	end,
	OnHeavy = function()
		combatActionEvent:FireServer("Heavy")
	end,
	OnDash = function()
		combatActionEvent:FireServer("Dash", getDashDirection())
	end,
	OnBlockStart = function()
		if not isHoldingBlock then
			isHoldingBlock = true
			combatActionEvent:FireServer("BlockStart")
		end
	end,
	OnBlockEnd = function()
		if isHoldingBlock then
			isHoldingBlock = false
			combatActionEvent:FireServer("BlockEnd")
		end
	end,
	OnSelectClass = function(classId: string)
		combatActionEvent:FireServer("SelectClass", classId)
	end,
})

-- Keyboard & Mouse Input
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		combatActionEvent:FireServer("Light")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		combatActionEvent:FireServer("Heavy")
	elseif input.KeyCode == Enum.KeyCode.E then
		combatActionEvent:FireServer("Light")
	elseif input.KeyCode == Enum.KeyCode.R then
		combatActionEvent:FireServer("Heavy")
	elseif input.KeyCode == Enum.KeyCode.Q then
		combatActionEvent:FireServer("Dash", getDashDirection())
	elseif input.KeyCode == Enum.KeyCode.F then
		if not isHoldingBlock then
			isHoldingBlock = true
			combatActionEvent:FireServer("BlockStart")
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.F then
		if isHoldingBlock then
			isHoldingBlock = false
			combatActionEvent:FireServer("BlockEnd")
		end
	end
end)

-- Procedural arm/sword swing animation via Motor6D (works on R15 & R6)
local function findRightShoulder(character: Model): Motor6D?
	local rUpper = character:FindFirstChild("RightUpperArm")
	if rUpper then
		local m = rUpper:FindFirstChild("RightShoulder")
		if m and m:IsA("Motor6D") then
			return m
		end
	end
	local torso = character:FindFirstChild("Torso")
	if torso then
		local m = torso:FindFirstChild("Right Shoulder")
		if m and m:IsA("Motor6D") then
			return m
		end
	end
	return nil
end

local function animateSwing(character: Model, isHeavy: boolean, comboStep: number)
	WeaponBuilder.SetTrailEnabled(character, true)
	task.delay(if isHeavy then 0.34 else 0.24, function()
		if character.Parent then
			WeaponBuilder.SetTrailEnabled(character, false)
		end
	end)

	local shoulder = findRightShoulder(character)
	if not shoulder then
		return
	end

	local startRot: CFrame
	local endRot: CFrame
	if isHeavy then
		startRot = CFrame.Angles(math.rad(145), math.rad(15), math.rad(-25))
		endRot = CFrame.Angles(math.rad(18), math.rad(-55), math.rad(25))
	elseif comboStep == 1 then
		startRot = CFrame.Angles(math.rad(85), math.rad(45), math.rad(-35))
		endRot = CFrame.Angles(math.rad(25), math.rad(-65), math.rad(40))
	elseif comboStep == 2 then
		startRot = CFrame.Angles(math.rad(75), math.rad(-60), math.rad(40))
		endRot = CFrame.Angles(math.rad(30), math.rad(65), math.rad(-35))
	else
		startRot = CFrame.Angles(math.rad(130), math.rad(0), math.rad(0))
		endRot = CFrame.Angles(math.rad(10), math.rad(0), math.rad(0))
	end

	local dur = if isHeavy then 0.24 else 0.16
	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not shoulder.Parent then
			conn:Disconnect()
			return
		end
		local elapsed = os.clock() - startTime
		if elapsed >= dur then
			shoulder.Transform = CFrame.identity
			conn:Disconnect()
			return
		end
		local t = elapsed / dur
		-- Ease-out curve for crisp sword snap
		local eased = 1 - (1 - t) * (1 - t)
		shoulder.Transform = startRot:Lerp(endRot, eased)
	end)
end

-- 3D sweeping neon slash arc (no external textures needed)
local function spawnSlashArc(character: Model, color: Color3, isHeavy: boolean, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local arc = Instance.new("Part")
	arc.Name = "SlashArc"
	arc.Anchored = true
	arc.CanCollide = false
	arc.CanQuery = false
	arc.CastShadow = false
	arc.Material = Enum.Material.Neon
	arc.Color = color
	arc.Transparency = 0.2

	local radius = if isHeavy then 10.5 elseif comboStep == 3 then 9.2 else 7.6
	-- Cylinder mesh axis is along X, so thin thickness goes in X and flat disc lies in YZ.
	arc.Size = Vector3.new(0.28, radius, radius * 0.65)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	mesh.Scale = Vector3.new(1, 1, 1)
	mesh.Parent = arc

	local tilt = if isHeavy then 0 elseif comboStep == 1 then 26 elseif comboStep == 2 then -26 else 8
	local baseCF = root.CFrame * CFrame.new(0, 0.6, -2.8) * CFrame.Angles(0, 0, math.rad(tilt))
	arc.CFrame = baseCF * CFrame.Angles(0, math.rad(-25), math.rad(90))
	arc.Parent = workspace

	TweenService:Create(arc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.12, radius * 1.28, radius * 0.85),
		CFrame = baseCF * CFrame.Angles(0, math.rad(35), math.rad(90)),
	}):Play()

	Debris:AddItem(arc, 0.22)
end

-- Impact spark ring & shards
local function spawnHitBurst(position: Vector3, color: Color3, big: boolean)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Ball
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(1, 1, 1)
	ring.Position = position
	ring.Parent = workspace

	local targetSize = if big then 8.5 else 4.8
	TweenService:Create(ring, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(targetSize, targetSize, targetSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.26)

	local count = if big then 9 else 5
	for _ = 1, count do
		local spark = Instance.new("Part")
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.Material = Enum.Material.Neon
		spark.Color = color
		spark.Size = Vector3.new(0.28, 0.28, 1.3)
		spark.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, 0)
		spark.Parent = workspace

		local dir = spark.CFrame.LookVector
		local dist = (if big then 6.5 else 4.0) + math.random() * 2.5
		TweenService:Create(spark, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(position + dir * dist) * spark.CFrame.Rotation,
			Size = Vector3.new(0.08, 0.08, 0.2),
			Transparency = 1,
		}):Play()
		Debris:AddItem(spark, 0.28)
	end
end

-- Brief white/red flash highlight on hit target
local function flashCharacter(character: Model, color: Color3)
	local hl = Instance.new("Highlight")
	hl.FillColor = color
	hl.FillTransparency = 0.18
	hl.OutlineColor = color
	hl.OutlineTransparency = 0.2
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = character

	TweenService:Create(hl, TweenInfo.new(0.18), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(hl, 0.22)
end

-- Floating world-space damage & status numbers
local function spawnFloatingText(position: Vector3, text: string, color: Color3, big: boolean?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	local jitter = Vector3.new((math.random() - 0.5) * 1.8, 1.4, (math.random() - 0.5) * 1.8)
	anchor.Position = position + jitter
	anchor.Parent = workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 170, 0, 44)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = if big then 26 else 19
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(10, 14, 24)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = bb

	TweenService:Create(anchor, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = anchor.Position + Vector3.new(0, 3.6, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(anchor, 0.72)
end

-- VFX Remote listener
combatFxEvent.OnClientEvent:Connect(function(data: { [string]: any })
	local fxType = data.Type

	if fxType == "Swing" then
		local char = data.Character :: Model?
		if char and char.Parent then
			animateSwing(char, data.IsHeavy == true, data.ComboStep or 1)
			spawnSlashArc(char, data.Color or Color3.fromRGB(0, 225, 255), data.IsHeavy == true, data.ComboStep or 1)
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				playLocalSound(
					if data.IsHeavy then "rbxasset://sounds/swordlunge.wav" else "rbxasset://sounds/swordslash.wav",
					root.Position,
					if data.IsHeavy then 0.5 else 0.35,
					if data.IsHeavy then 0.85 else (0.95 + math.random() * 0.2)
				)
			end
		end

	elseif fxType == "HeavyCharge" then
		local char = data.Character :: Model?
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Ball
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.Material = Enum.Material.ForceField
			ring.Color = data.Color or Color3.fromRGB(251, 191, 36)
			ring.Size = Vector3.new(9, 9, 9)
			ring.CFrame = root.CFrame
			ring.Parent = workspace
			TweenService:Create(ring, TweenInfo.new(data.Duration or 0.24), {
				Size = Vector3.new(2, 2, 2),
				Transparency = 0.85,
			}):Play()
			Debris:AddItem(ring, (data.Duration or 0.24) + 0.05)
		end

	elseif fxType == "Hit" then
		local pos = data.Position :: Vector3
		local big = data.Big == true
		local color = data.Color or Color3.fromRGB(255, 255, 255)
		spawnHitBurst(pos, color, big)

		if data.Target and data.Target:IsA("Model") then
			flashCharacter(data.Target, color)
		end

		local text = if data.Tag
			then (data.Tag .. "  -" .. tostring(data.Damage))
			else ("-" .. tostring(data.Damage) .. (if big then "!" else ""))
		spawnFloatingText(pos, text, color, big)
		playLocalSound("rbxasset://sounds/hit.wav", pos, if big then 0.55 else 0.36, if big then 0.82 else 1.05)

		-- Screen shake if local player hit or got hit
		local myChar = localPlayer.Character
		if data.Target == myChar then
			shakePower = math.max(shakePower, if big then 2.6 else 1.2)
		elseif data.Attacker == myChar then
			shakePower = math.max(shakePower, if big then 1.5 else 0.55)
			if big then
				kickFov(75, 0.08)
			end
		end

	elseif fxType == "FloatingText" then
		spawnFloatingText(data.Position, data.Text, data.Color or Color3.fromRGB(255, 255, 255), false)

	elseif fxType == "Dash" then
		local char = data.Character :: Model?
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			spawnHitBurst(root.Position, data.Color or Color3.fromRGB(168, 85, 247), false)
			if char == localPlayer.Character then
				kickFov(81, 0.14)
				playLocalSound("rbxasset://sounds/swordlunge.wav", nil, 0.28, 1.45)
			end
		end

	elseif fxType == "JumpPad" then
		spawnHitBurst(data.Position, Color3.fromRGB(0, 255, 200), true)

	elseif fxType == "KillFeed" then
		hud.AddKillFeed(data.Killer, data.Victim, data.StreakText, data.KillerColor)
	end
end)

-- HUD Remote listener
hudStateEvent.OnClientEvent:Connect(function(data: { [string]: any })
	if data.Type == "Stats" then
		hud.UpdateStats(data)
	elseif data.Type == "Mode" then
		hud.UpdateMode(data.Mode, data.PlayerCount)
	elseif data.Type == "Banner" then
		hud.ShowBanner(data.Title, data.Subtitle, data.Color)
	end
end)
