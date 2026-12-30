--!strict
-- CombatServer.luau
-- Server-authoritative PvP combat loop, class system, jump pads, health orbs,
-- leaderstats, kill streaks, and auto-fill AI sparring bots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local WeaponBuilder = require(Shared:WaitForChild("WeaponBuilder"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))

-- Ensure RemoteEvents folder exists
local remotesFolder = ReplicatedStorage:FindFirstChild("BladeArenaRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "BladeArenaRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(name: string): RemoteEvent
	local ev = remotesFolder:FindFirstChild(name)
	if ev and ev:IsA("RemoteEvent") then
		return ev
	end
	local created = Instance.new("RemoteEvent")
	created.Name = name
	created.Parent = remotesFolder
	return created
end

local combatActionEvent = ensureRemote("CombatAction")
local combatFxEvent = ensureRemote("CombatFX")
local hudStateEvent = ensureRemote("HudState")

-- Build the Arena
local arenaData = ArenaBuilder.Build()

-- Fighter state table keyed by Character Model
type FighterState = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Player: Player?, -- nil for AI bots
	DisplayName: string,
	IsBot: boolean,
	ClassId: string,
	Stamina: number,
	MaxStamina: number,
	ComboIndex: number,
	LastLightTime: number,
	AttackBusyUntil: number,
	LastHeavyTime: number,
	LastDashTime: number,
	IFramesUntil: number,
	StunnedUntil: number,
	IsBlocking: boolean,
	BlockStartedAt: number,
	LastCombatTime: number,
	LastDamageTime: number,
	LastAttacker: Model?,
	LastAttackerTime: number,
	Streak: number,
	ShieldPart: BasePart?,
	CrownPart: BasePart?,
}

local fighters: { [Model]: FighterState } = {}
local playerClasses: { [Player]: string } = {}
local playerBestStreak: { [Player]: number } = {}
local jumpPadCooldowns: { [Model]: number } = {}
local botCounter = 0

local function getClass(classId: string)
	return GameConfig.Classes[classId] or GameConfig.Classes[GameConfig.DefaultClass]
end

local function getRandomSpawnCFrame(): CFrame
	local spawns = arenaData.Spawns
	if #spawns == 0 then
		return CFrame.new(0, 6, 0)
	end
	local chosen = spawns[math.random(1, #spawns)]
	return chosen.CFrame + Vector3.new(0, 4.2, 0)
end

local function setModeBroadcast()
	local realCount = #Players:GetPlayers()
	local mode = if realCount >= 2 then "LIVE PVP" else "SPARRING ARENA"
	for _, player in ipairs(Players:GetPlayers()) do
		hudStateEvent:FireClient(player, {
			Type = "Mode",
			Mode = mode,
			PlayerCount = realCount,
		})
	end
end

local function pushHudState(state: FighterState)
	if not state.Player then
		return
	end
	local now = os.clock()
	local cls = getClass(state.ClassId)
	local heavyCd = math.max(0, (state.LastHeavyTime + GameConfig.Combat.Heavy.Cooldown) - now)
	local dashCd = math.max(0, (state.LastDashTime + cls.DashCooldown) - now)

	hudStateEvent:FireClient(state.Player, {
		Type = "Stats",
		Health = state.Humanoid.Health,
		MaxHealth = state.Humanoid.MaxHealth,
		Stamina = state.Stamina,
		MaxStamina = state.MaxStamina,
		ClassId = state.ClassId,
		Combo = state.ComboIndex,
		HeavyRemaining = heavyCd,
		HeavyDuration = GameConfig.Combat.Heavy.Cooldown,
		DashRemaining = dashCd,
		DashDuration = cls.DashCooldown,
		IsBlocking = state.IsBlocking,
		IsStunned = now < state.StunnedUntil,
		Streak = state.Streak,
	})
end

local function updateShieldVisual(state: FighterState, visible: boolean)
	if visible then
		if not state.ShieldPart or not state.ShieldPart.Parent then
			local cls = getClass(state.ClassId)
			local shield = Instance.new("Part")
			shield.Name = "EnergyShield"
			shield.Shape = Enum.PartType.Ball
			shield.Size = Vector3.new(7.4, 7.4, 7.4)
			shield.Material = Enum.Material.ForceField
			shield.Color = cls.AccentColor
			shield.Transparency = 0.25
			shield.CanCollide = false
			shield.CanTouch = false
			shield.CanQuery = false
			shield.Massless = true
			shield.CastShadow = false
			shield.CFrame = state.Root.CFrame

			local weld = Instance.new("WeldConstraint")
			weld.Part0 = state.Root
			weld.Part1 = shield
			weld.Parent = shield

			shield.Parent = state.Character
			state.ShieldPart = shield
		end
	else
		if state.ShieldPart then
			state.ShieldPart:Destroy()
			state.ShieldPart = nil
		end
	end
end

local function updateStreakCrown(state: FighterState)
	local shouldHaveCrown = state.Streak >= 3
	if shouldHaveCrown and (not state.CrownPart or not state.CrownPart.Parent) then
		local head = state.Character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local crown = Instance.new("Part")
			crown.Name = "StreakCrown"
			crown.Size = Vector3.new(1.5, 0.35, 1.5)
			crown.Color = Color3.fromRGB(255, 208, 46)
			crown.Material = Enum.Material.Neon
			crown.CanCollide = false
			crown.CanQuery = false
			crown.Massless = true
			crown.CFrame = head.CFrame * CFrame.new(0, 1.25, 0)

			local weld = Instance.new("Weld")
			weld.Part0 = head
			weld.Part1 = crown
			weld.C0 = CFrame.new(0, 1.25, 0)
			weld.Parent = crown

			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 208, 46)
			light.Brightness = 2
			light.Range = 12
			light.Parent = crown

			crown.Parent = state.Character
			state.CrownPart = crown
		end
	elseif not shouldHaveCrown and state.CrownPart then
		state.CrownPart:Destroy()
		state.CrownPart = nil
	end
end

local function updateMoveSpeed(state: FighterState)
	local now = os.clock()
	local cls = getClass(state.ClassId)
	if now < state.StunnedUntil then
		state.Humanoid.WalkSpeed = 4
		state.Humanoid.JumpPower = 10
	elseif state.IsBlocking then
		state.Humanoid.WalkSpeed = cls.WalkSpeed * GameConfig.Combat.Block.WalkSpeedFactor
		state.Humanoid.JumpPower = cls.JumpPower * 0.65
	else
		state.Humanoid.WalkSpeed = cls.WalkSpeed
		state.Humanoid.JumpPower = cls.JumpPower
	end
end

local function setBlocking(state: FighterState, active: boolean)
	local now = os.clock()
	if active then
		if state.IsBlocking or now < state.StunnedUntil or now < state.AttackBusyUntil then
			return
		end
		if state.Stamina < GameConfig.Combat.Block.MinStaminaToStart then
			return
		end
		state.IsBlocking = true
		state.BlockStartedAt = now
		updateShieldVisual(state, true)
		updateMoveSpeed(state)
		combatFxEvent:FireAllClients({
			Type = "BlockState",
			Character = state.Character,
			Active = true,
		})
	else
		if not state.IsBlocking then
			return
		end
		state.IsBlocking = false
		updateShieldVisual(state, false)
		updateMoveSpeed(state)
		combatFxEvent:FireAllClients({
			Type = "BlockState",
			Character = state.Character,
			Active = false,
		})
	end
end

local function applyImpulse(root: BasePart, velocity: Vector3)
	-- Preserve slight vertical momentum if already launched upward
	local cur = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, math.max(velocity.Y, cur.Y * 0.35), velocity.Z)
end

local function registerElimination(victim: FighterState)
	local now = os.clock()
	local killerState: FighterState? = nil
	if victim.LastAttacker and (now - victim.LastAttackerTime) <= 8.0 then
		killerState = fighters[victim.LastAttacker]
	end

	-- Update victim stats
	victim.Streak = 0
	updateStreakCrown(victim)
	if victim.Player then
		local ls = victim.Player:FindFirstChild("leaderstats")
		if ls then
			local deaths = ls:FindFirstChild("Deaths")
			local streak = ls:FindFirstChild("Streak")
			if deaths and deaths:IsA("IntValue") then
				deaths.Value += 1
			end
			if streak and streak:IsA("IntValue") then
				streak.Value = 0
			end
		end
	end

	local killerName = "The Arena"
	local streakBanner: string? = nil

	if killerState and killerState ~= victim then
		killerName = killerState.DisplayName
		killerState.Streak += 1
		updateStreakCrown(killerState)

		-- Reward killer with slight heal + stamina burst on KO
		if killerState.Humanoid.Health > 0 then
			killerState.Humanoid.Health = math.min(killerState.Humanoid.MaxHealth, killerState.Humanoid.Health + 18)
			killerState.Stamina = math.min(killerState.MaxStamina, killerState.Stamina + 35)
		end

		streakBanner = GameConfig.Streaks[killerState.Streak]

		if killerState.Player then
			local ls = killerState.Player:FindFirstChild("leaderstats")
			if ls then
				local kills = ls:FindFirstChild("Kills")
				local streak = ls:FindFirstChild("Streak")
				local best = ls:FindFirstChild("Best")
				if kills and kills:IsA("IntValue") then
					kills.Value += 1
				end
				if streak and streak:IsA("IntValue") then
					streak.Value = killerState.Streak
				end
				local prevBest = playerBestStreak[killerState.Player] or 0
				if killerState.Streak > prevBest then
					playerBestStreak[killerState.Player] = killerState.Streak
					if best and best:IsA("IntValue") then
						best.Value = killerState.Streak
					end
				end
			end

			hudStateEvent:FireClient(killerState.Player, {
				Type = "Banner",
				Title = streakBanner or "KO!",
				Subtitle = "Eliminated " .. victim.DisplayName,
				Color = Color3.fromRGB(0, 230, 255),
			})
		end
	end

	if victim.Player then
		hudStateEvent:FireClient(victim.Player, {
			Type = "Banner",
			Title = "ELIMINATED",
			Subtitle = "KO'd by " .. killerName .. " • Respawning...",
			Color = Color3.fromRGB(255, 76, 102),
		})
	end

	combatFxEvent:FireAllClients({
		Type = "KillFeed",
		Killer = killerName,
		Victim = victim.DisplayName,
		StreakText = streakBanner,
		KillerColor = if killerState then getClass(killerState.ClassId).BladeColor else Color3.fromRGB(160, 175, 200),
	})
end

local function createBillboardNameTag(character: Model, text: string, accent: Color3, isBot: boolean)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("OverheadTag")
	if old then
		old:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "OverheadTag"
	bb.Size = UDim2.new(0, 140, 0, 40)
	bb.StudsOffset = Vector3.new(0, 2.55, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 85
	bb.Parent = head

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0.56, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 14
	label.TextColor3 = if isBot then Color3.fromRGB(226, 232, 240) else Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.35
	label.Text = if isBot then ("[BOT] " .. text) else text
	label.Parent = bb

	local hpBg = Instance.new("Frame")
	hpBg.Name = "HpBg"
	hpBg.Size = UDim2.new(0.82, 0, 0.22, 0)
	hpBg.Position = UDim2.new(0.09, 0, 0.62, 0)
	hpBg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = bb

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(1, 0)
	bgCorner.Parent = hpBg

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = accent
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = hpFill

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthChanged:Connect(function(hp)
			local ratio = math.clamp(hp / math.max(1, humanoid.MaxHealth), 0, 1)
			hpFill.Size = UDim2.new(ratio, 0, 1, 0)
		end)
	end
end

local function performMeleeHit(attacker: FighterState, move: { [string]: any }, isHeavy: boolean, comboStep: number)
	local now = os.clock()
	local cls = getClass(attacker.ClassId)
	local origin = attacker.Root.Position + Vector3.new(0, 0.6, 0)
	local look = attacker.Root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	-- Broadcast swing visual to all clients immediately
	combatFxEvent:FireAllClients({
		Type = "Swing",
		Character = attacker.Character,
		IsHeavy = isHeavy,
		ComboStep = comboStep,
		Color = cls.BladeColor,
	})

	-- Spatial box query in front of the fighter
	local range = move.Range :: number
	local width = move.Width :: number
	local boxCF = CFrame.lookAt(origin + flatLook * (range * 0.5), origin + flatLook * range)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attacker.Character }

	local parts = workspace:GetPartBoundsInBox(boxCF, Vector3.new(width, 7.5, range), params)
	local hitTargets: { [Model]: boolean } = {}

	for _, part in ipairs(parts) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model ~= attacker.Character and not hitTargets[model] then
			local target = fighters[model]
			if target and target.Humanoid.Health > 0 then
				hitTargets[model] = true

				-- Respect spawn protection ForceField
				if model:FindFirstChildOfClass("ForceField") then
					continue
				end

				-- Respect dash i-frames
				if now < target.IFramesUntil then
					combatFxEvent:FireAllClients({
						Type = "FloatingText",
						Position = target.Root.Position + Vector3.new(0, 3.2, 0),
						Text = "DODGED",
						Color = Color3.fromRGB(125, 211, 252),
					})
					continue
				end

				local rawDamage = (move.Damage :: number) * cls.DamageMultiplier
				local hitDir = target.Root.Position - attacker.Root.Position
				local flatDir = Vector3.new(hitDir.X, 0, hitDir.Z)
				if flatDir.Magnitude < 0.01 then
					flatDir = flatLook
				else
					flatDir = flatDir.Unit
				end

				local targetCls = getClass(target.ClassId)
				local wasBlocked = false
				local wasGuardBreak = false
				local finalDamage = rawDamage

				if target.IsBlocking then
					if isHeavy and move.BreaksBlock then
						wasGuardBreak = true
						setBlocking(target, false)
						target.StunnedUntil = math.max(target.StunnedUntil, now + (move.GuardBreakStun :: number))
						target.Stamina = math.max(0, target.Stamina - 35)
						updateMoveSpeed(target)
					else
						wasBlocked = true
						finalDamage = rawDamage * (1 - targetCls.BlockDamageReduction)
						target.Stamina = math.max(0, target.Stamina - GameConfig.Combat.Block.HitStaminaCost)
						if target.Stamina <= 0 then
							wasGuardBreak = true
							wasBlocked = false
							setBlocking(target, false)
							target.StunnedUntil = math.max(target.StunnedUntil, now + 0.9)
							updateMoveSpeed(target)
						end
					end
				end

				finalDamage = math.max(1, math.round(finalDamage))
				target.LastAttacker = attacker.Character
				target.LastAttackerTime = now
				target.LastCombatTime = now
				target.LastDamageTime = now
				attacker.LastCombatTime = now

				target.Humanoid:TakeDamage(finalDamage)

				if wasGuardBreak then
					applyImpulse(target.Root, flatDir * (move.Knockback :: number) * 0.72 + Vector3.new(0, 18, 0))
					combatFxEvent:FireAllClients({
						Type = "Hit",
						Target = target.Character,
						Position = target.Root.Position,
						Damage = finalDamage,
						Color = Color3.fromRGB(255, 196, 46),
						Tag = "GUARD BREAK!",
						Big = true,
						Attacker = attacker.Character,
					})
				elseif wasBlocked then
					applyImpulse(target.Root, flatDir * 12 + Vector3.new(0, 4, 0))
					combatFxEvent:FireAllClients({
						Type = "Hit",
						Target = target.Character,
						Position = target.Root.Position,
						Damage = finalDamage,
						Color = Color3.fromRGB(125, 211, 252),
						Tag = "BLOCKED",
						Big = false,
						Attacker = attacker.Character,
					})
				else
					local stunDur = (move.Hitstun :: number) or 0.25
					target.StunnedUntil = math.max(target.StunnedUntil, now + stunDur)
					updateMoveSpeed(target)
					applyImpulse(target.Root, flatDir * (move.Knockback :: number) + Vector3.new(0, (move.Lift :: number), 0))
					combatFxEvent:FireAllClients({
						Type = "Hit",
						Target = target.Character,
						Position = target.Root.Position,
						Damage = finalDamage,
						Color = if isHeavy or comboStep == 3 then Color3.fromRGB(255, 92, 122) else Color3.fromRGB(255, 255, 255),
						Tag = nil,
						Big = isHeavy or comboStep == 3,
						Attacker = attacker.Character,
					})
				end

				pushHudState(target)
			end
		end
	end
end

local function executeLightAttack(state: FighterState)
	local now = os.clock()
	if state.Humanoid.Health <= 0 then
		return
	end
	if now < state.AttackBusyUntil or now < state.StunnedUntil then
		return
	end

	if state.IsBlocking then
		setBlocking(state, false)
	end

	if now - state.LastLightTime > GameConfig.Combat.ComboResetTime then
		state.ComboIndex = 0
	end

	state.ComboIndex = (state.ComboIndex % #GameConfig.Combat.LightCombo) + 1
	local move = GameConfig.Combat.LightCombo[state.ComboIndex]

	if state.Stamina < move.StaminaCost then
		state.ComboIndex = 1
		move = GameConfig.Combat.LightCombo[1]
	end

	state.Stamina = math.max(0, state.Stamina - move.StaminaCost)
	state.LastLightTime = now
	state.AttackBusyUntil = now + move.Cooldown
	state.LastCombatTime = now

	-- Subtle forward lunge on attacks so fights feel snappy
	local look = state.Root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude > 0.01 then
		flatLook = flatLook.Unit
		applyImpulse(state.Root, flatLook * (if state.ComboIndex == 3 then 30 else 16))
	end

	performMeleeHit(state, move, false, state.ComboIndex)
	pushHudState(state)
end

local function executeHeavyAttack(state: FighterState)
	local now = os.clock()
	local heavy = GameConfig.Combat.Heavy
	if state.Humanoid.Health <= 0 then
		return
	end
	if now < state.AttackBusyUntil or now < state.StunnedUntil then
		return
	end
	if now - state.LastHeavyTime < heavy.Cooldown then
		return
	end
	if state.Stamina < heavy.StaminaCost then
		return
	end

	if state.IsBlocking then
		setBlocking(state, false)
	end

	state.Stamina -= heavy.StaminaCost
	state.LastHeavyTime = now
	state.AttackBusyUntil = now + heavy.Windup + 0.42
	state.ComboIndex = 0
	state.LastCombatTime = now

	local cls = getClass(state.ClassId)
	combatFxEvent:FireAllClients({
		Type = "HeavyCharge",
		Character = state.Character,
		Color = cls.BladeColor,
		Duration = heavy.Windup,
	})

	pushHudState(state)

	task.delay(heavy.Windup, function()
		if not fighters[state.Character] or state.Humanoid.Health <= 0 then
			return
		end
		if os.clock() < state.StunnedUntil then
			return
		end
		local look = state.Root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude > 0.01 then
			applyImpulse(state.Root, flatLook.Unit * 34 + Vector3.new(0, 6, 0))
		end
		performMeleeHit(state, heavy, true, 0)
	end)
end

local function executeDash(state: FighterState, moveDir: Vector3?)
	local now = os.clock()
	local cls = getClass(state.ClassId)
	if state.Humanoid.Health <= 0 then
		return
	end
	if now < state.StunnedUntil then
		return
	end
	if now - state.LastDashTime < cls.DashCooldown then
		return
	end
	if state.Stamina < GameConfig.Combat.Dash.StaminaCost then
		return
	end

	if state.IsBlocking then
		setBlocking(state, false)
	end

	local dir = moveDir or state.Root.CFrame.LookVector
	if typeof(dir) ~= "Vector3" then
		dir = state.Root.CFrame.LookVector
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 then
		local look = state.Root.CFrame.LookVector
		flat = Vector3.new(look.X, 0, look.Z)
	end
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(0, 0, -1)
	end
	flat = flat.Unit

	state.Stamina -= GameConfig.Combat.Dash.StaminaCost
	state.LastDashTime = now
	state.IFramesUntil = now + GameConfig.Combat.Dash.IFrames

	local dashVel = flat * cls.DashSpeed
	state.Root.AssemblyLinearVelocity = Vector3.new(dashVel.X, math.max(state.Root.AssemblyLinearVelocity.Y, 6), dashVel.Z)

	combatFxEvent:FireAllClients({
		Type = "Dash",
		Character = state.Character,
		Direction = flat,
		Color = cls.BladeColor,
	})

	pushHudState(state)
end

local function applyClassToState(state: FighterState, classId: string)
	local cls = getClass(classId)
	state.ClassId = cls.Id
	state.MaxStamina = cls.MaxStamina
	state.Stamina = cls.MaxStamina
	state.Humanoid.MaxHealth = cls.MaxHealth
	state.Humanoid.Health = cls.MaxHealth
	state.Humanoid.WalkSpeed = cls.WalkSpeed
	state.Humanoid.JumpPower = cls.JumpPower
	state.Humanoid.UseJumpPower = true

	WeaponBuilder.AttachBlade(state.Character, cls.BladeColor, cls.BladeLength)
	createBillboardNameTag(state.Character, state.DisplayName, cls.AccentColor, state.IsBot)
	updateMoveSpeed(state)
	pushHudState(state)
end

local function bindFighterCharacter(character: Model, player: Player?, displayName: string, classId: string, isBot: boolean): FighterState?
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not humanoid or not root then
		return nil
	end

	local cls = getClass(classId)
	local state: FighterState = {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Player = player,
		DisplayName = displayName,
		IsBot = isBot,
		ClassId = cls.Id,
		Stamina = cls.MaxStamina,
		MaxStamina = cls.MaxStamina,
		ComboIndex = 0,
		LastLightTime = 0,
		AttackBusyUntil = 0,
		LastHeavyTime = 0,
		LastDashTime = 0,
		IFramesUntil = 0,
		StunnedUntil = 0,
		IsBlocking = false,
		BlockStartedAt = 0,
		LastCombatTime = 0,
		LastDamageTime = 0,
		LastAttacker = nil,
		LastAttackerTime = 0,
		Streak = 0,
		ShieldPart = nil,
		CrownPart = nil,
	}

	fighters[character] = state
	character:SetAttribute("IsFighter", true)
	character:SetAttribute("IsBot", isBot)

	-- Brief spawn protection
	local ff = Instance.new("ForceField")
	ff.Visible = true
	ff.Parent = character
	task.delay(GameConfig.Combat.SpawnProtection, function()
		if ff and ff.Parent then
			ff:Destroy()
		end
	end)

	-- Place at arena spawn ring
	root.CFrame = getRandomSpawnCFrame()

	task.defer(function()
		if fighters[character] then
			applyClassToState(state, classId)
		end
	end)

	humanoid.Died:Connect(function()
		setBlocking(state, false)
		registerElimination(state)
		fighters[character] = nil

		if player then
			task.delay(GameConfig.Combat.RespawnDelay, function()
				if player.Parent then
					player:LoadCharacter()
				end
			end)
		end
	end)

	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			fighters[character] = nil
		end
	end)

	return state
end

-- Create a self-contained articulated R6-style AI Sparring Bot rig
local function createBotRig(name: string, accentColor: Color3): Model
	local model = Instance.new("Model")
	model.Name = name

	local armorColor = Color3.fromRGB(36, 44, 62)
	local skinColor = Color3.fromRGB(220, 228, 240)

	local function part(pName: string, size: Vector3, color: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = pName
		p.Size = size
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end

	local hrp = part("HumanoidRootPart", Vector3.new(2, 2, 1), armorColor)
	hrp.Transparency = 1
	hrp.CanCollide = false

	local torso = part("Torso", Vector3.new(2, 2, 1), armorColor, Enum.Material.Metal)
	local head = part("Head", Vector3.new(1.25, 1.25, 1.25), skinColor)
	local rightArm = part("Right Arm", Vector3.new(1, 2, 1), armorColor)
	local leftArm = part("Left Arm", Vector3.new(1, 2, 1), armorColor)
	local rightLeg = part("Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(26, 32, 46))
	local leftLeg = part("Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(26, 32, 46))

	-- Glowing visor on bot head
	local visor = part("Visor", Vector3.new(1.05, 0.28, 0.2), accentColor, Enum.Material.Neon)
	visor.CanCollide = false
	visor.Massless = true
	local visorWeld = Instance.new("Weld")
	visorWeld.Part0 = head
	visorWeld.Part1 = visor
	visorWeld.C0 = CFrame.new(0, 0.1, -0.58)
	visorWeld.Parent = visor

	-- Glowing chest core
	local core = part("ChestCore", Vector3.new(0.55, 0.55, 0.16), accentColor, Enum.Material.Neon)
	core.CanCollide = false
	core.Massless = true
	local coreWeld = Instance.new("Weld")
	coreWeld.Part0 = torso
	coreWeld.Part1 = core
	coreWeld.C0 = CFrame.new(0, 0.2, -0.52)
	coreWeld.Parent = core

	local function motor(mName: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = mName
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = c0
		m.C1 = c1
		m.Parent = p0
	end

	motor("RootJoint", hrp, torso, CFrame.new(0, 0, 0), CFrame.new(0, 0, 0))
	motor("Neck", torso, head, CFrame.new(0, 1.5, 0), CFrame.new(0, 0, 0))
	motor("Right Shoulder", torso, rightArm, CFrame.new(1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	motor("Left Shoulder", torso, leftArm, CFrame.new(-1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	motor("Right Hip", torso, rightLeg, CFrame.new(0.5, -1, 0), CFrame.new(0, 1, 0))
	motor("Left Hip", torso, leftLeg, CFrame.new(-0.5, -1, 0), CFrame.new(0, 1, 0))

	local hum = Instance.new("Humanoid")
	hum.Name = "Humanoid"
	hum.RigType = Enum.HumanoidRigType.R6
	hum.BreakJointsOnDeath = false
	hum.Parent = model

	model.PrimaryPart = hrp
	model.Parent = workspace
	return model
end

local activeBots: { Model } = {}

local function spawnBot()
	botCounter += 1
	local names = GameConfig.Bots.Names
	local botName = names[((botCounter - 1) % #names) + 1]
	local classOrder = GameConfig.ClassOrder
	local classId = classOrder[((botCounter - 1) % #classOrder) + 1]
	local cls = getClass(classId)

	local rig = createBotRig(botName, cls.BladeColor)
	local state = bindFighterCharacter(rig, nil, botName, classId, true)
	if not state then
		rig:Destroy()
		return
	end

	table.insert(activeBots, rig)

	state.Humanoid.Died:Connect(function()
		task.delay(2.2, function()
			if rig and rig.Parent then
				rig:Destroy()
			end
		end)
	end)
end

local function syncBotPopulation()
	if not GameConfig.Bots.Enabled then
		return
	end
	-- Prune dead/destroyed bot references
	for i = #activeBots, 1, -1 do
		local b = activeBots[i]
		if not b or not b.Parent or not fighters[b] then
			table.remove(activeBots, i)
		end
	end

	local realPlayers = #Players:GetPlayers()
	local needed = math.max(0, GameConfig.Bots.MinTotalFighters - realPlayers)

	if #activeBots < needed then
		spawnBot()
	elseif #activeBots > needed then
		local removeBot = table.remove(activeBots)
		if removeBot and removeBot.Parent then
			fighters[removeBot] = nil
			removeBot:Destroy()
		end
	end
end

-- Handle Jump Pads
for _, pad in ipairs(arenaData.JumpPads) do
	pad.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end
		local state = fighters[character]
		if not state or state.Humanoid.Health <= 0 then
			return
		end
		local now = os.clock()
		local last = jumpPadCooldowns[character] or 0
		if now - last < GameConfig.Arena.JumpPadCooldown then
			return
		end
		jumpPadCooldowns[character] = now

		local v = state.Root.AssemblyLinearVelocity
		state.Root.AssemblyLinearVelocity = Vector3.new(v.X * 1.15, GameConfig.Arena.JumpPadBoostY, v.Z * 1.15)
		combatFxEvent:FireAllClients({
			Type = "JumpPad",
			Position = pad.Position,
		})
	end)
end

-- Health Orb Pickups
local function spawnHealthOrb(anchorPos: Vector3)
	local orb = Instance.new("Part")
	orb.Name = "HealthOrb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(2.4, 2.4, 2.4)
	orb.Color = Color3.fromRGB(52, 211, 153)
	orb.Material = Enum.Material.Neon
	orb.Anchored = true
	orb.CanCollide = false
	orb.Position = anchorPos
	orb.Parent = workspace:FindFirstChild(GameConfig.Arena.FolderName) or workspace

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(52, 211, 153)
	light.Brightness = 2
	light.Range = 14
	light.Parent = orb

	local claimed = false
	local startY = anchorPos.Y
	local phase = math.random() * math.pi * 2

	local bobConn: RBXScriptConnection
	bobConn = RunService.Heartbeat:Connect(function()
		if not orb.Parent then
			bobConn:Disconnect()
			return
		end
		orb.Position = Vector3.new(anchorPos.X, startY + math.sin(os.clock() * 2.6 + phase) * 0.75, anchorPos.Z)
	end)

	orb.Touched:Connect(function(hit)
		if claimed then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end
		local state = fighters[character]
		if not state or state.Humanoid.Health <= 0 then
			return
		end
		if state.Humanoid.Health >= state.Humanoid.MaxHealth then
			return
		end

		claimed = true
		bobConn:Disconnect()
		local healed = math.min(GameConfig.Arena.HealthOrbHeal, state.Humanoid.MaxHealth - state.Humanoid.Health)
		state.Humanoid.Health += healed
		state.Stamina = math.min(state.MaxStamina, state.Stamina + 25)

		combatFxEvent:FireAllClients({
			Type = "FloatingText",
			Position = orb.Position + Vector3.new(0, 1.5, 0),
			Text = "+" .. math.round(healed) .. " HP",
			Color = Color3.fromRGB(74, 222, 128),
		})
		orb:Destroy()

		task.delay(GameConfig.Arena.HealthOrbRespawn, function()
			spawnHealthOrb(anchorPos)
		end)
	end)
end

for _, anchor in ipairs(arenaData.OrbAnchors) do
	spawnHealthOrb(anchor)
end

-- Client RemoteEvent handler
combatActionEvent.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
	if type(action) ~= "string" then
		return
	end

	if action == "SelectClass" and type(payload) == "string" and GameConfig.Classes[payload] then
		playerClasses[player] = payload
		local char = player.Character
		if char and fighters[char] then
			local state = fighters[char]
			local outOfCombat = (os.clock() - state.LastCombatTime) > 2.5
			if outOfCombat and state.Humanoid.Health > 0 then
				applyClassToState(state, payload)
				hudStateEvent:FireClient(player, {
					Type = "Banner",
					Title = GameConfig.Classes[payload].Name,
					Subtitle = GameConfig.Classes[payload].Tagline,
					Color = GameConfig.Classes[payload].AccentColor,
				})
			else
				hudStateEvent:FireClient(player, {
					Type = "Banner",
					Title = "CLASS QUEUED",
					Subtitle = GameConfig.Classes[payload].Name .. " activates on respawn",
					Color = GameConfig.Classes[payload].AccentColor,
				})
			end
		end
		return
	end

	local character = player.Character
	if not character then
		return
	end
	local state = fighters[character]
	if not state or state.Humanoid.Health <= 0 then
		return
	end

	if action == "Light" then
		executeLightAttack(state)
	elseif action == "Heavy" then
		executeHeavyAttack(state)
	elseif action == "Dash" then
		executeDash(state, payload)
	elseif action == "BlockStart" then
		setBlocking(state, true)
	elseif action == "BlockEnd" then
		setBlocking(state, false)
	end
end)

-- Player lifecycle
local function onPlayerAdded(player: Player)
	playerClasses[player] = GameConfig.DefaultClass
	playerBestStreak[player] = 0

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Value = 0
	kills.Parent = ls

	local deaths = Instance.new("IntValue")
	deaths.Name = "Deaths"
	deaths.Value = 0
	deaths.Parent = ls

	local streak = Instance.new("IntValue")
	streak.Name = "Streak"
	streak.Value = 0
	streak.Parent = ls

	local best = Instance.new("IntValue")
	best.Name = "Best"
	best.Value = 0
	best.Parent = ls

	player.CharacterAdded:Connect(function(character)
		local clsId = playerClasses[player] or GameConfig.DefaultClass
		bindFighterCharacter(character, player, player.DisplayName, clsId, false)
	end)

	if player.Character then
		local clsId = playerClasses[player] or GameConfig.DefaultClass
		bindFighterCharacter(player.Character, player, player.DisplayName, clsId, false)
	end

	setModeBroadcast()
	syncBotPopulation()
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	playerClasses[player] = nil
	playerBestStreak[player] = nil
	task.defer(function()
		setModeBroadcast()
		syncBotPopulation()
	end)
end)

for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existingPlayer)
end

-- Main server heartbeat: stamina, regen, stun recovery, fall safety, HUD sync
local hudAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()
	hudAccum += dt
	local sendHud = hudAccum >= 0.08
	if sendHud then
		hudAccum = 0
	end

	for char, state in pairs(fighters) do
		if not char.Parent or state.Humanoid.Health <= 0 then
			fighters[char] = nil
			continue
		end

		local cls = getClass(state.ClassId)

		-- Stamina drain / regen
		if state.IsBlocking then
			state.Stamina = math.max(0, state.Stamina - GameConfig.Combat.Block.StaminaDrainPerSec * dt)
			if state.Stamina <= 0 then
				setBlocking(state, false)
			end
		elseif now > state.AttackBusyUntil then
			state.Stamina = math.min(state.MaxStamina, state.Stamina + cls.StaminaRegen * dt)
		end

		-- Gentle passive healing when out of combat
		if (now - state.LastDamageTime) > GameConfig.Combat.PassiveHealDelay and state.Humanoid.Health < state.Humanoid.MaxHealth then
			state.Humanoid.Health = math.min(state.Humanoid.MaxHealth, state.Humanoid.Health + GameConfig.Combat.PassiveHealPerSec * dt)
		end

		-- Recover speed after stun ends
		if state.Humanoid.WalkSpeed < cls.WalkSpeed * 0.6 and not state.IsBlocking and now >= state.StunnedUntil then
			updateMoveSpeed(state)
		end

		-- Safety teleport if someone somehow glitches under the arena
		if state.Root.Position.Y < GameConfig.Arena.KillPlaneY then
			state.Root.CFrame = getRandomSpawnCFrame()
			state.Root.AssemblyLinearVelocity = Vector3.zero
		end

		if sendHud and state.Player then
			pushHudState(state)
		end
	end
end)

-- AI Sparring Bot Brain Loop
task.spawn(function()
	while true do
		task.wait(GameConfig.Bots.ThinkInterval)
		syncBotPopulation()

		local now = os.clock()
		for _, botModel in ipairs(activeBots) do
			local bot = fighters[botModel]
			if not bot or bot.Humanoid.Health <= 0 then
				continue
			end

			-- Find nearest living enemy (prioritize real players slightly so solo fights feel lively)
			local target: FighterState? = nil
			local bestScore = math.huge

			for otherModel, other in pairs(fighters) do
				if otherModel ~= botModel and other.Humanoid.Health > 0 and not otherModel:FindFirstChildOfClass("ForceField") then
					local dist = (other.Root.Position - bot.Root.Position).Magnitude
					if dist < GameConfig.Bots.AggroRange then
						local score = dist * (if other.IsBot then 1.28 else 0.92)
						if score < bestScore then
							bestScore = score
							target = other
						end
					end
				end
			end

			if not target then
				continue
			end

			local toTarget = target.Root.Position - bot.Root.Position
			local flatDist = Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude
			local flatDir = if flatDist > 0.01 then Vector3.new(toTarget.X, 0, toTarget.Z).Unit else Vector3.new(0, 0, -1)

			-- Face opponent smoothly
			bot.Root.CFrame = CFrame.lookAt(bot.Root.Position, Vector3.new(target.Root.Position.X, bot.Root.Position.Y, target.Root.Position.Z))

			-- Simple tactical AI behavior
			if flatDist > GameConfig.Bots.AttackRange then
				local strafe = flatDir:Cross(Vector3.yAxis) * (if math.sin(now * 1.4 + bot.Root.Position.X * 0.03) > 0 then 0.35 else -0.35)
				bot.Humanoid:MoveTo(bot.Root.Position + (flatDir + strafe) * 10)
				if bot.IsBlocking then
					setBlocking(bot, false)
				end
				-- Occasional gap-closing dash
				if flatDist > 18 and flatDist < 34 and math.random() < 0.06 then
					executeDash(bot, flatDir)
				end
			else
				bot.Humanoid:MoveTo(bot.Root.Position)
				local roll = math.random()
				if target.IsBlocking and (now - bot.LastHeavyTime) >= GameConfig.Combat.Heavy.Cooldown then
					executeHeavyAttack(bot)
				elseif roll < 0.08 and not bot.IsBlocking then
					setBlocking(bot, true)
					task.delay(0.55, function()
						if fighters[botModel] then
							setBlocking(bot, false)
						end
					end)
				elseif roll < 0.16 and (now - bot.LastHeavyTime) >= GameConfig.Combat.Heavy.Cooldown then
					executeHeavyAttack(bot)
				elseif roll < 0.62 then
					executeLightAttack(bot)
				elseif roll < 0.72 then
					executeDash(bot, -flatDir + flatDir:Cross(Vector3.yAxis) * (if math.random() < 0.5 then 0.6 else -0.6))
				end
			end
		end
	end
end)

print("[Blade Arena] Server ready!")
