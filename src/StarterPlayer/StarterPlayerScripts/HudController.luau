--!strict
-- HudController.luau
-- Builds the responsive Blade Arena UI programmatically:
-- Health/Stamina bars, animated damage ghost bar, combo badge, ability cooldown buttons
-- (clickable/tappable for Mobile), kill feed, banners, mode pill, and Class Selector.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

export type HudCallbacks = {
	OnLight: () -> (),
	OnHeavy: () -> (),
	OnDash: () -> (),
	OnBlockStart: () -> (),
	OnBlockEnd: () -> (),
	OnSelectClass: (classId: string) -> (),
}

local HudController = {}

local function addCorner(inst: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

local function addStroke(inst: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function HudController.Create(callbacks: HudCallbacks)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local old = playerGui:FindFirstChild("BladeArenaHUD")
	if old then
		old:Destroy()
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "BladeArenaHUD"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui

	local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	-- Top-Center Mode Pill
	local modePill = Instance.new("Frame")
	modePill.Name = "ModePill"
	modePill.AnchorPoint = Vector2.new(0.5, 0)
	modePill.Position = UDim2.new(0.5, 0, 0, 14)
	modePill.Size = UDim2.new(0, 190, 0, 30)
	modePill.BackgroundColor3 = Color3.fromRGB(12, 18, 32)
	modePill.BackgroundTransparency = 0.22
	modePill.Parent = screen
	addCorner(modePill, UDim.new(1, 0))
	addStroke(modePill, Color3.fromRGB(0, 215, 255), 1.4, 0.35)

	local modeDot = Instance.new("Frame")
	modeDot.Size = UDim2.new(0, 8, 0, 8)
	modeDot.AnchorPoint = Vector2.new(0, 0.5)
	modeDot.Position = UDim2.new(0, 14, 0.5, 0)
	modeDot.BackgroundColor3 = Color3.fromRGB(0, 235, 190)
	modeDot.BorderSizePixel = 0
	modeDot.Parent = modePill
	addCorner(modeDot, UDim.new(1, 0))

	local modeText = Instance.new("TextLabel")
	modeText.BackgroundTransparency = 1
	modeText.Position = UDim2.new(0, 28, 0, 0)
	modeText.Size = UDim2.new(1, -36, 1, 0)
	modeText.Font = Enum.Font.GothamBold
	modeText.TextSize = 12
	modeText.TextColor3 = Color3.fromRGB(235, 244, 255)
	modeText.Text = "BLADE ARENA"
	modeText.TextXAlignment = Enum.TextXAlignment.Left
	modeText.Parent = modePill

	-- Top-Center Announcement Banner
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 62)
	banner.Size = UDim2.new(0, 340, 0, 68)
	banner.BackgroundColor3 = Color3.fromRGB(10, 15, 28)
	banner.BackgroundTransparency = 1
	banner.Visible = false
	banner.Parent = screen
	addCorner(banner, UDim.new(0, 14))
	local bannerStroke = addStroke(banner, Color3.fromRGB(0, 225, 255), 1.8, 1)

	local bannerTitle = Instance.new("TextLabel")
	bannerTitle.BackgroundTransparency = 1
	bannerTitle.Size = UDim2.new(1, -20, 0.56, 0)
	bannerTitle.Position = UDim2.new(0, 10, 0, 4)
	bannerTitle.Font = Enum.Font.GothamBlack
	bannerTitle.TextSize = 26
	bannerTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	bannerTitle.TextTransparency = 1
	bannerTitle.Text = ""
	bannerTitle.Parent = banner

	local bannerSub = Instance.new("TextLabel")
	bannerSub.BackgroundTransparency = 1
	bannerSub.Size = UDim2.new(1, -20, 0.36, 0)
	bannerSub.Position = UDim2.new(0, 10, 0.56, 0)
	bannerSub.Font = Enum.Font.GothamMedium
	bannerSub.TextSize = 13
	bannerSub.TextColor3 = Color3.fromRGB(210, 225, 245)
	bannerSub.TextTransparency = 1
	bannerSub.Text = ""
	bannerSub.Parent = banner

	-- Top-Right Kill Feed
	local killFeed = Instance.new("Frame")
	killFeed.Name = "KillFeed"
	killFeed.AnchorPoint = Vector2.new(1, 0)
	killFeed.Position = UDim2.new(1, -16, 0, 56)
	killFeed.Size = UDim2.new(0, 270, 0, 170)
	killFeed.BackgroundTransparency = 1
	killFeed.Parent = screen

	local feedLayout = Instance.new("UIListLayout")
	feedLayout.Padding = UDim.new(0, 6)
	feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	feedLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
	feedLayout.Parent = killFeed

	-- Top-Left Class Switcher
	local classBtn = Instance.new("TextButton")
	classBtn.Name = "ClassButton"
	classBtn.Position = UDim2.new(0, 16, 0, 14)
	classBtn.Size = UDim2.new(0, 152, 0, 36)
	classBtn.BackgroundColor3 = Color3.fromRGB(14, 21, 38)
	classBtn.BackgroundTransparency = 0.16
	classBtn.Font = Enum.Font.GothamBold
	classBtn.TextSize = 12
	classBtn.TextColor3 = Color3.fromRGB(240, 248, 255)
	classBtn.Text = "CLASS: STRIKER  ▾"
	classBtn.AutoButtonColor = true
	classBtn.Parent = screen
	addCorner(classBtn, UDim.new(0, 10))
	local classBtnStroke = addStroke(classBtn, Color3.fromRGB(0, 225, 255), 1.5, 0.25)

	local classDrawer = Instance.new("Frame")
	classDrawer.Name = "ClassDrawer"
	classDrawer.Position = UDim2.new(0, 16, 0, 58)
	classDrawer.Size = UDim2.new(0, 216, 0, 198)
	classDrawer.BackgroundColor3 = Color3.fromRGB(12, 17, 30)
	classDrawer.BackgroundTransparency = 0.08
	classDrawer.Visible = false
	classDrawer.Parent = screen
	addCorner(classDrawer, UDim.new(0, 12))
	addStroke(classDrawer, Color3.fromRGB(71, 85, 105), 1.2, 0.25)

	local drawerPad = Instance.new("UIPadding")
	drawerPad.PaddingTop = UDim.new(0, 10)
	drawerPad.PaddingBottom = UDim.new(0, 10)
	drawerPad.PaddingLeft = UDim.new(0, 10)
	drawerPad.PaddingRight = UDim.new(0, 10)
	drawerPad.Parent = classDrawer

	local drawerLayout = Instance.new("UIListLayout")
	drawerLayout.Padding = UDim.new(0, 8)
	drawerLayout.Parent = classDrawer

	local classCardStrokes: { [string]: UIStroke } = {}
	for _, classId in ipairs(GameConfig.ClassOrder) do
		local cls = GameConfig.Classes[classId]
		local card = Instance.new("TextButton")
		card.Name = "Class_" .. classId
		card.Size = UDim2.new(1, 0, 0, 54)
		card.BackgroundColor3 = Color3.fromRGB(22, 30, 50)
		card.BackgroundTransparency = 0.15
		card.Text = ""
		card.AutoButtonColor = true
		card.Parent = classDrawer
		addCorner(card, UDim.new(0, 9))
		local st = addStroke(card, cls.AccentColor, 1.5, 0.45)
		classCardStrokes[classId] = st

		local dot = Instance.new("Frame")
		dot.Size = UDim2.new(0, 6, 1, -16)
		dot.Position = UDim2.new(0, 8, 0, 8)
		dot.BackgroundColor3 = cls.BladeColor
		dot.BorderSizePixel = 0
		dot.Parent = card
		addCorner(dot, UDim.new(1, 0))

		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Position = UDim2.new(0, 22, 0, 6)
		title.Size = UDim2.new(1, -28, 0, 22)
		title.Font = Enum.Font.GothamBlack
		title.TextSize = 14
		title.TextColor3 = Color3.fromRGB(255, 255, 255)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = cls.Name
		title.Parent = card

		local sub = Instance.new("TextLabel")
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.new(0, 22, 0, 28)
		sub.Size = UDim2.new(1, -28, 0, 18)
		sub.Font = Enum.Font.GothamMedium
		sub.TextSize = 11
		sub.TextColor3 = Color3.fromRGB(178, 195, 220)
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.Text = cls.Tagline
		sub.Parent = card

		card.Activated:Connect(function()
			classDrawer.Visible = false
			callbacks.OnSelectClass(classId)
		end)
	end

	classBtn.Activated:Connect(function()
		classDrawer.Visible = not classDrawer.Visible
	end)

	-- Bottom-Center Fighter HUD
	local bottom = Instance.new("Frame")
	bottom.Name = "BottomHUD"
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.new(0.5, 0, 1, -18)
	bottom.Size = UDim2.new(0, 396, 0, 122)
	bottom.BackgroundTransparency = 1
	bottom.Parent = screen

	-- Streak & Combo Badges above HP bar
	local statusRow = Instance.new("Frame")
	statusRow.Size = UDim2.new(1, 0, 0, 24)
	statusRow.BackgroundTransparency = 1
	statusRow.Parent = bottom

	local comboLabel = Instance.new("TextLabel")
	comboLabel.Name = "ComboLabel"
	comboLabel.AnchorPoint = Vector2.new(1, 0.5)
	comboLabel.Position = UDim2.new(1, -4, 0.5, 0)
	comboLabel.Size = UDim2.new(0, 130, 1, 0)
	comboLabel.BackgroundTransparency = 1
	comboLabel.Font = Enum.Font.GothamBlack
	comboLabel.TextSize = 14
	comboLabel.TextColor3 = Color3.fromRGB(251, 191, 36)
	comboLabel.TextXAlignment = Enum.TextXAlignment.Right
	comboLabel.Text = ""
	comboLabel.Parent = statusRow

	local streakLabel = Instance.new("TextLabel")
	streakLabel.Name = "StreakLabel"
	streakLabel.AnchorPoint = Vector2.new(0, 0.5)
	streakLabel.Position = UDim2.new(0, 4, 0.5, 0)
	streakLabel.Size = UDim2.new(0, 160, 1, 0)
	streakLabel.BackgroundTransparency = 1
	streakLabel.Font = Enum.Font.GothamBold
	streakLabel.TextSize = 12
	streakLabel.TextColor3 = Color3.fromRGB(125, 211, 252)
	streakLabel.TextXAlignment = Enum.TextXAlignment.Left
	streakLabel.Text = ""
	streakLabel.Parent = statusRow

	-- Health Bar Container
	local hpBack = Instance.new("Frame")
	hpBack.Position = UDim2.new(0, 0, 0, 28)
	hpBack.Size = UDim2.new(1, 0, 0, 22)
	hpBack.BackgroundColor3 = Color3.fromRGB(15, 21, 36)
	hpBack.BackgroundTransparency = 0.14
	hpBack.ClipsDescendants = true
	hpBack.Parent = bottom
	addCorner(hpBack, UDim.new(0, 8))
	addStroke(hpBack, Color3.fromRGB(51, 65, 85), 1.4, 0.25)

	local hpGhost = Instance.new("Frame")
	hpGhost.Size = UDim2.new(1, 0, 1, 0)
	hpGhost.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	hpGhost.BackgroundTransparency = 0.35
	hpGhost.BorderSizePixel = 0
	hpGhost.Parent = hpBack
	addCorner(hpGhost, UDim.new(0, 8))

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBack
	addCorner(hpFill, UDim.new(0, 8))

	local hpText = Instance.new("TextLabel")
	hpText.BackgroundTransparency = 1
	hpText.Size = UDim2.new(1, -16, 1, 0)
	hpText.Position = UDim2.new(0, 8, 0, 0)
	hpText.Font = Enum.Font.GothamBlack
	hpText.TextSize = 12
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.TextStrokeTransparency = 0.55
	hpText.Text = "100 / 100"
	hpText.ZIndex = 3
	hpText.Parent = hpBack

	-- Stamina Bar Container
	local stamBack = Instance.new("Frame")
	stamBack.Position = UDim2.new(0, 0, 0, 54)
	stamBack.Size = UDim2.new(1, 0, 0, 9)
	stamBack.BackgroundColor3 = Color3.fromRGB(15, 21, 36)
	stamBack.BackgroundTransparency = 0.2
	stamBack.ClipsDescendants = true
	stamBack.Parent = bottom
	addCorner(stamBack, UDim.new(1, 0))

	local stamFill = Instance.new("Frame")
	stamFill.Size = UDim2.new(1, 0, 1, 0)
	stamFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	stamFill.BorderSizePixel = 0
	stamFill.Parent = stamBack
	addCorner(stamFill, UDim.new(1, 0))

	-- 4 Ability Buttons (also work as Touch controls!)
	local abilities = Instance.new("Frame")
	abilities.Position = UDim2.new(0, 0, 0, 70)
	abilities.Size = UDim2.new(1, 0, 0, 50)
	abilities.BackgroundTransparency = 1
	abilities.Parent = bottom

	local abLayout = Instance.new("UIListLayout")
	abLayout.FillDirection = Enum.FillDirection.Horizontal
	abLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	abLayout.Padding = UDim.new(0, 10)
	abLayout.Parent = abilities

	local function makeAbilityBtn(name: string, label: string, keyText: string, accent: Color3)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.new(0, 91, 1, 0)
		btn.BackgroundColor3 = Color3.fromRGB(15, 23, 40)
		btn.BackgroundTransparency = 0.14
		btn.Text = ""
		btn.ClipsDescendants = true
		btn.AutoButtonColor = true
		btn.Parent = abilities
		addCorner(btn, UDim.new(0, 10))
		local stroke = addStroke(btn, accent, 1.5, 0.3)

		local cdOverlay = Instance.new("Frame")
		cdOverlay.Name = "Cooldown"
		cdOverlay.AnchorPoint = Vector2.new(0, 1)
		cdOverlay.Position = UDim2.new(0, 0, 1, 0)
		cdOverlay.Size = UDim2.new(1, 0, 0, 0)
		cdOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		cdOverlay.BackgroundTransparency = 0.42
		cdOverlay.BorderSizePixel = 0
		cdOverlay.ZIndex = 2
		cdOverlay.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.new(0, 0, 0, 7)
		lbl.Size = UDim2.new(1, 0, 0, 20)
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 13
		lbl.TextColor3 = Color3.fromRGB(248, 250, 252)
		lbl.Text = label
		lbl.ZIndex = 3
		lbl.Parent = btn

		local key = Instance.new("TextLabel")
		key.BackgroundTransparency = 1
		key.Position = UDim2.new(0, 0, 0, 27)
		key.Size = UDim2.new(1, 0, 0, 16)
		key.Font = Enum.Font.GothamBold
		key.TextSize = 10
		key.TextColor3 = accent
		key.Text = keyText
		key.ZIndex = 3
		key.Parent = btn

		local cdText = Instance.new("TextLabel")
		cdText.BackgroundTransparency = 1
		cdText.Size = UDim2.new(1, 0, 1, 0)
		cdText.Font = Enum.Font.GothamBlack
		cdText.TextSize = 17
		cdText.TextColor3 = Color3.fromRGB(255, 255, 255)
		cdText.Text = ""
		cdText.ZIndex = 4
		cdText.Parent = btn

		return btn, cdOverlay, cdText, stroke
	end

	local lightBtn = makeAbilityBtn("LightBtn", "SLASH", if isTouchOnly then "TAP" else "LMB / E", Color3.fromRGB(0, 225, 255))
	local heavyBtn, heavyCdOverlay, heavyCdText = makeAbilityBtn("HeavyBtn", "HEAVY", if isTouchOnly then "BREAK" else "RMB / R", Color3.fromRGB(251, 191, 36))
	local dashBtn, dashCdOverlay, dashCdText = makeAbilityBtn("DashBtn", "DASH", if isTouchOnly then "DODGE" else "Q", Color3.fromRGB(168, 85, 247))
	local blockBtn, _, _, blockStroke = makeAbilityBtn("BlockBtn", "BLOCK", if isTouchOnly then "HOLD" else "F", Color3.fromRGB(56, 189, 248))

	lightBtn.Activated:Connect(function()
		callbacks.OnLight()
	end)
	heavyBtn.Activated:Connect(function()
		callbacks.OnHeavy()
	end)
	dashBtn.Activated:Connect(function()
		callbacks.OnDash()
	end)
	blockBtn.MouseButton1Down:Connect(function()
		callbacks.OnBlockStart()
	end)
	blockBtn.MouseButton1Up:Connect(function()
		callbacks.OnBlockEnd()
	end)
	blockBtn.MouseLeave:Connect(function()
		callbacks.OnBlockEnd()
	end)

	-- Bottom-Left Compact Control Tip (desktop only)
	if not isTouchOnly then
		local hint = Instance.new("TextLabel")
		hint.AnchorPoint = Vector2.new(0, 1)
		hint.Position = UDim2.new(0, 16, 1, -18)
		hint.Size = UDim2.new(0, 240, 0, 56)
		hint.BackgroundTransparency = 1
		hint.Font = Enum.Font.GothamMedium
		hint.TextSize = 11
		hint.TextColor3 = Color3.fromRGB(180, 196, 222)
		hint.TextTransparency = 0.25
		hint.TextXAlignment = Enum.TextXAlignment.Left
		hint.TextYAlignment = Enum.TextYAlignment.Bottom
		hint.Text = "LMB/E: 3-Hit Combo\nRMB/R: Guard Break Heavy\nQ: Dash (i-frames)  •  F: Hold Block"
		hint.Parent = screen
	end

	-- API returned to CombatClient
	local lastHpRatio = 1
	local bannerSeq = 0
	local feedOrder = 0

	local api = {}

	function api.UpdateStats(data: { [string]: any })
		local hpRatio = math.clamp((data.Health or 0) / math.max(1, data.MaxHealth or 100), 0, 1)
		local stamRatio = math.clamp((data.Stamina or 0) / math.max(1, data.MaxStamina or 100), 0, 1)

		hpFill.Size = UDim2.new(hpRatio, 0, 1, 0)
		hpText.Text = string.format("%d / %d", math.ceil(data.Health or 0), math.round(data.MaxHealth or 100))

		-- Color shift as health drops
		if hpRatio > 0.55 then
			hpFill.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
		elseif hpRatio > 0.28 then
			hpFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
		else
			hpFill.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
		end

		if hpRatio < lastHpRatio then
			TweenService:Create(hpGhost, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.new(hpRatio, 0, 1, 0),
			}):Play()
		else
			hpGhost.Size = UDim2.new(hpRatio, 0, 1, 0)
		end
		lastHpRatio = hpRatio

		TweenService:Create(stamFill, TweenInfo.new(0.08), {
			Size = UDim2.new(stamRatio, 0, 1, 0),
		}):Play()

		-- Cooldowns
		local hRem = data.HeavyRemaining or 0
		local hDur = math.max(0.01, data.HeavyDuration or 2.6)
		if hRem > 0.05 then
			heavyCdOverlay.Size = UDim2.new(1, 0, math.clamp(hRem / hDur, 0, 1), 0)
			heavyCdText.Text = string.format("%.1f", hRem)
		else
			heavyCdOverlay.Size = UDim2.new(1, 0, 0, 0)
			heavyCdText.Text = ""
		end

		local dRem = data.DashRemaining or 0
		local dDur = math.max(0.01, data.DashDuration or 1.1)
		if dRem > 0.05 then
			dashCdOverlay.Size = UDim2.new(1, 0, math.clamp(dRem / dDur, 0, 1), 0)
			dashCdText.Text = string.format("%.1f", dRem)
		else
			dashCdOverlay.Size = UDim2.new(1, 0, 0, 0)
			dashCdText.Text = ""
		end

		-- Block highlight
		blockStroke.Thickness = if data.IsBlocking then 2.8 else 1.5
		blockStroke.Transparency = if data.IsBlocking then 0 else 0.3

		-- Combo & streak badges
		local combo = data.Combo or 0
		comboLabel.Text = if combo > 0 then ("COMBO " .. combo .. " / 3") else ""
		local streak = data.Streak or 0
		streakLabel.Text = if streak > 0 then ("STREAK: " .. streak) else ""

		-- Active class indicator
		local clsId = data.ClassId or GameConfig.DefaultClass
		local cls = GameConfig.Classes[clsId]
		if cls then
			classBtn.Text = "CLASS: " .. cls.Name .. "  ▾"
			classBtnStroke.Color = cls.AccentColor
			for id, st in pairs(classCardStrokes) do
				st.Transparency = if id == clsId then 0 else 0.55
				st.Thickness = if id == clsId then 2.2 else 1.2
			end
		end
	end

	function api.UpdateMode(mode: string, playerCount: number)
		modeText.Text = if mode == "LIVE PVP"
			then ("LIVE PVP  •  " .. playerCount .. " PLAYERS")
			else "SPARRING ARENA  •  BOTS ON"
		modeDot.BackgroundColor3 = if mode == "LIVE PVP"
			then Color3.fromRGB(244, 63, 94)
			else Color3.fromRGB(0, 235, 190)
	end

	function api.ShowBanner(title: string, subtitle: string, color: Color3?)
		bannerSeq += 1
		local mySeq = bannerSeq
		local accent = color or Color3.fromRGB(0, 225, 255)

		banner.Visible = true
		bannerTitle.Text = title
		bannerSub.Text = subtitle
		bannerStroke.Color = accent
		bannerTitle.TextColor3 = accent

		TweenService:Create(banner, TweenInfo.new(0.18), { BackgroundTransparency = 0.14 }):Play()
		TweenService:Create(bannerStroke, TweenInfo.new(0.18), { Transparency = 0.15 }):Play()
		TweenService:Create(bannerTitle, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
		TweenService:Create(bannerSub, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()

		task.delay(2.2, function()
			if bannerSeq ~= mySeq then
				return
			end
			TweenService:Create(banner, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(bannerStroke, TweenInfo.new(0.28), { Transparency = 1 }):Play()
			TweenService:Create(bannerTitle, TweenInfo.new(0.28), { TextTransparency = 1 }):Play()
			local last = TweenService:Create(bannerSub, TweenInfo.new(0.28), { TextTransparency = 1 })
			last:Play()
			last.Completed:Connect(function()
				if bannerSeq == mySeq then
					banner.Visible = false
				end
			end)
		end)
	end

	function api.AddKillFeed(killer: string, victim: string, streakText: string?, color: Color3?)
		feedOrder += 1
		local entry = Instance.new("Frame")
		entry.LayoutOrder = feedOrder
		entry.Size = UDim2.new(0, 0, 0, 26)
		entry.AutomaticSize = Enum.AutomaticSize.X
		entry.BackgroundColor3 = Color3.fromRGB(12, 18, 32)
		entry.BackgroundTransparency = 0.2
		entry.Parent = killFeed
		addCorner(entry, UDim.new(0, 7))
		addStroke(entry, color or Color3.fromRGB(0, 215, 255), 1.1, 0.35)

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = entry

		local txt = Instance.new("TextLabel")
		txt.BackgroundTransparency = 1
		txt.Size = UDim2.new(0, 0, 1, 0)
		txt.AutomaticSize = Enum.AutomaticSize.X
		txt.Font = Enum.Font.GothamBold
		txt.TextSize = 12
		txt.TextColor3 = Color3.fromRGB(240, 246, 255)
		local suffix = if streakText then ("  [" .. streakText .. "]") else ""
		txt.Text = killer .. "  ⚔  " .. victim .. suffix
		txt.Parent = entry

		-- Keep at most 4 items
		local items = {}
		for _, child in ipairs(killFeed:GetChildren()) do
			if child:IsA("Frame") then
				table.insert(items, child)
			end
		end
		if #items > 4 then
			table.sort(items, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			items[1]:Destroy()
		end

		task.delay(4.8, function()
			if entry and entry.Parent then
				TweenService:Create(entry, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
				local t = TweenService:Create(txt, TweenInfo.new(0.3), { TextTransparency = 1 })
				t:Play()
				t.Completed:Connect(function()
					if entry.Parent then
						entry:Destroy()
					end
				end)
			end
		end)
	end

	return api
end

return HudController
