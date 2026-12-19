--!strict
-- 아이패드 터치 최적화 HUD, 펫 가방 모달, 난이도 토글, 황금 알 부화 연출 UI 모듈

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local HudController = {}

local function formatTime(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d", math.floor(whole / 60), whole % 60)
end

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number, transparency: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.Parent = parent
end

function HudController.start(notifyEvent: RemoteEvent, requestEvent: RemoteEvent)
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local existing = playerGui:FindFirstChild("SpiralHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SpiralHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	local ownedPets: { string } = {}
	local equippedPetId: string? = nil
	local currentRing = 0
	local objDone = 0
	local objNeeded = 3
	local isHardMode = false

	------------------------------------------------------------
	-- 1) 상단 중앙 상태바 (iPad 미니에서도 좌측 버튼·우측 리더보드와 안 겹침)
	------------------------------------------------------------
	local topBar = Instance.new("Frame")
	topBar.Name = "TopStatusBar"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 24, 0, 10)
	topBar.Size = UDim2.new(0, 356, 0, 44)
	topBar.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
	topBar.BackgroundTransparency = 0.2
	topBar.Parent = screenGui
	makeCorner(topBar, 22)
	makeStroke(topBar, Color3.fromRGB(255, 255, 255), 1.5, 0.65)

	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 6)
	topLayout.Parent = topBar

	local function makeStat(name: string, text: string, color: Color3, width: number): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.Size = UDim2.new(0, width, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.TextColor3 = color
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextSize = 16
		lbl.Parent = topBar
		return lbl
	end

	local ringLabel = makeStat("RingLabel", "🌀 로비", Color3.fromRGB(255, 255, 255), 96)
	local objLabel = makeStat("ObjLabel", "🎯 -/-", Color3.fromRGB(255, 225, 95), 76)
	local powerLabel = makeStat("PowerLabel", "💪 0", Color3.fromRGB(130, 235, 255), 92)
	local shieldLabel = makeStat("ShieldLabel", "🛡️ 0", Color3.fromRGB(175, 255, 165), 62)

	------------------------------------------------------------
	-- 2) 좌측 상단 터치 버튼 (높이 44px, .Activated 사용)
	------------------------------------------------------------
	local actionBar = Instance.new("Frame")
	actionBar.Name = "ActionButtons"
	actionBar.Position = UDim2.new(0, 10, 0, 10)
	actionBar.Size = UDim2.new(0, 228, 0, 44)
	actionBar.BackgroundTransparency = 1
	actionBar.Parent = screenGui

	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	actionLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actionLayout.Padding = UDim.new(0, 6)
	actionLayout.Parent = actionBar

	local function makeButton(name: string, text: string, bg: Color3, width: number): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.new(0, width, 0, 44)
		btn.BackgroundColor3 = bg
		btn.Text = text
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Font = Enum.Font.FredokaOne
		btn.TextSize = 14
		btn.Parent = actionBar
		makeCorner(btn, 14)
		makeStroke(btn, Color3.fromRGB(255, 255, 255), 1.5, 0.7)
		return btn
	end

	local lobbyBtn = makeButton("LobbyBtn", "🏠 로비", Color3.fromRGB(65, 140, 240), 70)
	local petBtn = makeButton("PetBtn", "🐾 펫", Color3.fromRGB(165, 100, 245), 68)
	local modeBtn = makeButton("ModeBtn", "🟢 일반", Color3.fromRGB(60, 185, 105), 76)

	------------------------------------------------------------
	-- 3) 중앙 토스트 배너 & 런닝머신 힘 팝업
	------------------------------------------------------------
	local toast = Instance.new("TextLabel")
	toast.Name = "ToastBanner"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 68)
	toast.Size = UDim2.new(0, 380, 0, 48)
	toast.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	toast.BackgroundTransparency = 1
	toast.TextColor3 = Color3.fromRGB(255, 235, 95)
	toast.TextTransparency = 1
	toast.Font = Enum.Font.FredokaOne
	toast.TextSize = 22
	toast.Visible = false
	toast.Parent = screenGui
	makeCorner(toast, 16)

	local toastStroke = Instance.new("UIStroke")
	toastStroke.Color = Color3.fromRGB(255, 235, 95)
	toastStroke.Thickness = 2
	toastStroke.Transparency = 1
	toastStroke.Parent = toast

	local powerPopup = Instance.new("TextLabel")
	powerPopup.Name = "PowerPopup"
	powerPopup.AnchorPoint = Vector2.new(0.5, 0)
	powerPopup.Position = UDim2.new(0.5, 0, 0, 118)
	powerPopup.Size = UDim2.new(0, 160, 0, 30)
	powerPopup.BackgroundTransparency = 1
	powerPopup.TextColor3 = Color3.fromRGB(130, 240, 255)
	powerPopup.TextStrokeTransparency = 1
	powerPopup.TextTransparency = 1
	powerPopup.Font = Enum.Font.FredokaOne
	powerPopup.TextSize = 22
	powerPopup.Visible = false
	powerPopup.Parent = screenGui

	local toastToken = 0
	local function showToast(text: string, color: Color3, duration: number)
		toastToken += 1
		local current = toastToken
		toast.Text = text
		toast.TextColor3 = color
		toastStroke.Color = color
		toast.Visible = true
		toast.BackgroundTransparency = 1
		toast.TextTransparency = 1
		toastStroke.Transparency = 1

		local fadeIn = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(toast, fadeIn, { BackgroundTransparency = 0.2, TextTransparency = 0 }):Play()
		TweenService:Create(toastStroke, fadeIn, { Transparency = 0.3 }):Play()

		task.delay(duration, function()
			if toastToken ~= current then
				return
			end
			local fadeOut = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local t = TweenService:Create(toast, fadeOut, { BackgroundTransparency = 1, TextTransparency = 1 })
			TweenService:Create(toastStroke, fadeOut, { Transparency = 1 }):Play()
			t:Play()
			t.Completed:Wait()
			if toastToken == current then
				toast.Visible = false
			end
		end)
	end

	local powerPopupToken = 0
	local function showPowerPopup(gain: number)
		powerPopupToken += 1
		local current = powerPopupToken
		powerPopup.Text = "+" .. tostring(gain) .. " 💪"
		powerPopup.Position = UDim2.new(0.5, 0, 0, 120)
		powerPopup.TextTransparency = 0
		powerPopup.TextStrokeTransparency = 0.25
		powerPopup.Visible = true

		local tw = TweenService:Create(
			powerPopup,
			TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = UDim2.new(0.5, 0, 0, 92),
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			}
		)
		tw:Play()
		tw.Completed:Connect(function()
			if powerPopupToken == current then
				powerPopup.Visible = false
			end
		end)
	end

	------------------------------------------------------------
	-- 4) 펫 가방 모달
	------------------------------------------------------------
	local petModal = Instance.new("Frame")
	petModal.Name = "PetBagModal"
	petModal.AnchorPoint = Vector2.new(0.5, 0.5)
	petModal.Position = UDim2.new(0.5, 0, 0.5, 0)
	petModal.Size = UDim2.new(0, 400, 0, 340)
	petModal.BackgroundColor3 = Color3.fromRGB(26, 33, 52)
	petModal.BackgroundTransparency = 0.05
	petModal.Visible = false
	petModal.Parent = screenGui
	makeCorner(petModal, 22)
	makeStroke(petModal, Color3.fromRGB(190, 130, 255), 2.5, 0.2)

	local petTitle = Instance.new("TextLabel")
	petTitle.Size = UDim2.new(1, -60, 0, 48)
	petTitle.Position = UDim2.new(0, 18, 0, 10)
	petTitle.BackgroundTransparency = 1
	petTitle.Text = "🐾 내 펫 가방"
	petTitle.TextColor3 = Color3.fromRGB(255, 240, 160)
	petTitle.Font = Enum.Font.FredokaOne
	petTitle.TextSize = 24
	petTitle.TextXAlignment = Enum.TextXAlignment.Left
	petTitle.Parent = petModal

	local petClose = Instance.new("TextButton")
	petClose.Size = UDim2.new(0, 40, 0, 40)
	petClose.Position = UDim2.new(1, -48, 0, 12)
	petClose.BackgroundColor3 = Color3.fromRGB(235, 85, 90)
	petClose.Text = "✕"
	petClose.TextColor3 = Color3.fromRGB(255, 255, 255)
	petClose.Font = Enum.Font.FredokaOne
	petClose.TextSize = 20
	petClose.Parent = petModal
	makeCorner(petClose, 12)

	local petScroll = Instance.new("ScrollingFrame")
	petScroll.Size = UDim2.new(1, -28, 1, -76)
	petScroll.Position = UDim2.new(0, 14, 0, 62)
	petScroll.BackgroundTransparency = 1
	petScroll.BorderSizePixel = 0
	petScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	petScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	petScroll.ScrollBarThickness = 6
	petScroll.Parent = petModal

	local petListLayout = Instance.new("UIListLayout")
	petListLayout.Padding = UDim.new(0, 8)
	petListLayout.Parent = petScroll

	local function renderPetBag()
		for _, child in ipairs(petScroll:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end

		if #ownedPets == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 120)
			empty.BackgroundTransparency = 1
			empty.Text = "아직 펫이 없어요!\n7바퀴를 돌아 중앙 황금 알을 열어보세요! 🥚"
			empty.TextColor3 = Color3.fromRGB(205, 215, 235)
			empty.Font = Enum.Font.FredokaOne
			empty.TextSize = 18
			empty.TextWrapped = true
			empty.Parent = petScroll
			return
		end

		for _, petId in ipairs(ownedPets) do
			local spec = Config.PETS[petId]
			if not spec then
				continue
			end

			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 66)
			row.BackgroundColor3 = Color3.fromRGB(38, 48, 72)
			row.Parent = petScroll
			makeCorner(row, 14)
			makeStroke(row, spec.rarityColor, 1.5, 0.35)

			local info = Instance.new("TextLabel")
			info.Size = UDim2.new(1, -110, 1, -8)
			info.Position = UDim2.new(0, 12, 0, 4)
			info.BackgroundTransparency = 1
			info.TextXAlignment = Enum.TextXAlignment.Left
			info.TextColor3 = Color3.fromRGB(245, 248, 255)
			info.Font = Enum.Font.FredokaOne
			info.TextSize = 15
			info.TextWrapped = true
			info.Text = string.format(
				"[%s] %s\n🛡️%d | 속도+%.1f | 훈련 x%.1f",
				spec.rarity,
				spec.name,
				spec.shields,
				spec.speedBonus,
				spec.trainMultiplier
			)
			info.Parent = row

			local isEquipped = (equippedPetId == petId)
			local equipBtn = Instance.new("TextButton")
			equipBtn.Size = UDim2.new(0, 86, 0, 40)
			equipBtn.AnchorPoint = Vector2.new(1, 0.5)
			equipBtn.Position = UDim2.new(1, -10, 0.5, 0)
			equipBtn.BackgroundColor3 = if isEquipped then Color3.fromRGB(65, 195, 110) else Color3.fromRGB(70, 135, 245)
			equipBtn.Text = if isEquipped then "장착중" else "장착"
			equipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			equipBtn.Font = Enum.Font.FredokaOne
			equipBtn.TextSize = 15
			equipBtn.Parent = row
			makeCorner(equipBtn, 12)

			equipBtn.Activated:Connect(function()
				if equippedPetId ~= petId then
					requestEvent:FireServer("EquipPet", petId)
				end
			end)
		end
	end

	------------------------------------------------------------
	-- 5) 황금 알 부화 축하 모달
	------------------------------------------------------------
	local eggModal = Instance.new("Frame")
	eggModal.Name = "EggHatchModal"
	eggModal.AnchorPoint = Vector2.new(0.5, 0.5)
	eggModal.Position = UDim2.new(0.5, 0, 0.5, 0)
	eggModal.Size = UDim2.new(0, 390, 0, 310)
	eggModal.BackgroundColor3 = Color3.fromRGB(28, 36, 56)
	eggModal.BackgroundTransparency = 0.04
	eggModal.Visible = false
	eggModal.Parent = screenGui
	makeCorner(eggModal, 24)
	local eggStroke = Instance.new("UIStroke")
	eggStroke.Color = Color3.fromRGB(255, 215, 65)
	eggStroke.Thickness = 3
	eggStroke.Parent = eggModal

	local eggHeader = Instance.new("TextLabel")
	eggHeader.Size = UDim2.new(1, -24, 0, 44)
	eggHeader.Position = UDim2.new(0, 12, 0, 14)
	eggHeader.BackgroundTransparency = 1
	eggHeader.Text = "🥚 황금 알 부화 중..."
	eggHeader.TextColor3 = Color3.fromRGB(255, 232, 100)
	eggHeader.Font = Enum.Font.FredokaOne
	eggHeader.TextSize = 26
	eggHeader.Parent = eggModal

	local eggIcon = Instance.new("TextLabel")
	eggIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	eggIcon.Position = UDim2.new(0.5, 0, 0, 118)
	eggIcon.Size = UDim2.new(0, 110, 0, 96)
	eggIcon.BackgroundTransparency = 1
	eggIcon.Text = "🥚"
	eggIcon.TextSize = 76
	eggIcon.Font = Enum.Font.FredokaOne
	eggIcon.Parent = eggModal

	local eggResult = Instance.new("TextLabel")
	eggResult.Size = UDim2.new(1, -30, 0, 74)
	eggResult.Position = UDim2.new(0, 15, 0, 166)
	eggResult.BackgroundTransparency = 1
	eggResult.TextColor3 = Color3.fromRGB(245, 248, 255)
	eggResult.Font = Enum.Font.FredokaOne
	eggResult.TextSize = 18
	eggResult.Text = ""
	eggResult.TextWrapped = true
	eggResult.Parent = eggModal

	local eggOkBtn = Instance.new("TextButton")
	eggOkBtn.AnchorPoint = Vector2.new(0.5, 1)
	eggOkBtn.Position = UDim2.new(0.5, 0, 1, -18)
	eggOkBtn.Size = UDim2.new(0, 200, 0, 48)
	eggOkBtn.BackgroundColor3 = Color3.fromRGB(65, 200, 105)
	eggOkBtn.Text = "🎉 멋지다!"
	eggOkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	eggOkBtn.Font = Enum.Font.FredokaOne
	eggOkBtn.TextSize = 20
	eggOkBtn.Visible = false
	eggOkBtn.Parent = eggModal
	makeCorner(eggOkBtn, 16)

	local function playEggHatchSequence(eggType: string, petSpec: Config.PetSpec, clearTime: number)
		petModal.Visible = false
		eggModal.Visible = true
		eggOkBtn.Visible = false
		eggStroke.Color = Color3.fromRGB(255, 215, 65)
		eggHeader.Text = "🥚 " .. eggType .. " 부화 중..."
		eggHeader.TextColor3 = Color3.fromRGB(255, 232, 100)
		eggIcon.Text = "🥚"
		eggIcon.Rotation = 0
		eggResult.Text = "두근두근... 어떤 펫이 나올까?"

		task.spawn(function()
			for i = 1, 8 do
				eggIcon.Rotation = if i % 2 == 0 then 16 else -16
				task.wait(0.11)
			end
			eggIcon.Rotation = 0
			eggIcon.Text = "🐾"
			eggStroke.Color = petSpec.rarityColor
			eggHeader.Text = string.format("✨ [%s] %s!", petSpec.rarity, petSpec.name)
			eggHeader.TextColor3 = petSpec.rarityColor
			eggResult.Text = string.format(
				"⏱️ 완주 기록: %s\n🛡️ 실드 %d개 | 속도 +%.1f | 점프 +%.1f\n💪 런닝머신 훈련 x%.1f배!",
				formatTime(clearTime),
				petSpec.shields,
				petSpec.speedBonus,
				petSpec.jumpBonus,
				petSpec.trainMultiplier
			)
			eggOkBtn.Visible = true
		end)
	end

	------------------------------------------------------------
	-- 6) 버튼 & 속성 & 서버 이벤트 연결
	------------------------------------------------------------
	local function updateModeVisual()
		if isHardMode then
			modeBtn.Text = "🔥 하드"
			modeBtn.BackgroundColor3 = Color3.fromRGB(225, 85, 60)
		else
			modeBtn.Text = "🟢 일반"
			modeBtn.BackgroundColor3 = Color3.fromRGB(60, 185, 105)
		end
	end

	local function updateStatusLabels()
		if currentRing <= 0 then
			ringLabel.Text = "🌀 로비"
			objLabel.Text = "🎯 -/-"
		else
			ringLabel.Text = string.format("🌀 %d/%d링", currentRing, Config.TOTAL_RINGS)
			objLabel.Text = string.format("🎯 %d/%d", objDone, objNeeded)
		end
		local shields = localPlayer:GetAttribute("Shields")
		shieldLabel.Text = "🛡️ " .. tostring(if typeof(shields) == "number" then shields else 0)
	end

	lobbyBtn.Activated:Connect(function()
		requestEvent:FireServer("ReturnLobby")
	end)
	petBtn.Activated:Connect(function()
		renderPetBag()
		petModal.Visible = not petModal.Visible
	end)
	petClose.Activated:Connect(function()
		petModal.Visible = false
	end)
	modeBtn.Activated:Connect(function()
		if currentRing > 0 then
			showToast("로비에서 난이도를 바꿀 수 있어요!", Color3.fromRGB(255, 200, 120), 1.6)
			return
		end
		requestEvent:FireServer("ToggleHardMode")
	end)
	eggOkBtn.Activated:Connect(function()
		eggModal.Visible = false
	end)

	localPlayer:GetAttributeChangedSignal("Shields"):Connect(updateStatusLabels)
	localPlayer:GetAttributeChangedSignal("HardMode"):Connect(function()
		isHardMode = (localPlayer:GetAttribute("HardMode") == true)
		updateModeVisual()
	end)

	task.spawn(function()
		local ls = localPlayer:WaitForChild("leaderstats", 15)
		if not ls then
			return
		end
		local powerVal = ls:WaitForChild("Power", 10) :: IntValue?
		if powerVal then
			local function refreshPower()
				powerLabel.Text = "💪 " .. tostring(powerVal.Value)
			end
			refreshPower()
			powerVal.Changed:Connect(refreshPower)
		end
	end)

	notifyEvent.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end

		if payload.type == "ArenaStarted" then
			currentRing = payload.ring or 1
			objDone = 0
			objNeeded = payload.needed or 3
			updateStatusLabels()
			showToast("🌀 1링 출발! 기믹 3개를 해결하세요!", Color3.fromRGB(145, 255, 170), 2.2)
		elseif payload.type == "ObjectiveUpdated" then
			objDone = payload.done or 0
			objNeeded = payload.needed or 3
			updateStatusLabels()
		elseif payload.type == "GateUnlocked" then
			showToast("✨ 안쪽 게이트 OPEN! 링으로 들어가세요!", Color3.fromRGB(130, 255, 180), 2.4)
		elseif payload.type == "GateLocked" then
			showToast(string.format("🔒 기믹을 먼저 완료하세요! (%d/%d)", payload.done or 0, payload.needed or 3), Color3.fromRGB(255, 170, 120), 1.8)
		elseif payload.type == "WrongOrder" then
			showToast(string.format("⚠️ %d번 스위치를 먼저 눌러요!", payload.expected or 1), Color3.fromRGB(255, 145, 120), 1.8)
		elseif payload.type == "RingCleared" then
			local cleared = payload.clearedRing or 0
			local nextRing = payload.nextRing or 0
			if nextRing > 0 then
				currentRing = nextRing
				objDone = 0
				objNeeded = payload.needed or 3
				updateStatusLabels()
				local orderTip = if payload.ordered then " (순서대로!)" else ""
				showToast(
					string.format("💥 %d링 와장창! %d링: %s%s", cleared, nextRing, payload.nextName or "", orderTip),
					Color3.fromRGB(255, 230, 100),
					2.6
				)
			else
				currentRing = 0
				updateStatusLabels()
			end
		elseif payload.type == "ShieldBlocked" then
			updateStatusLabels()
			showToast(string.format("🛡️ 펫 실드 방어! (남은 실드 %d)", payload.remaining or 0), Color3.fromRGB(130, 235, 255), 1.8)
		elseif payload.type == "TrainingTick" then
			if typeof(payload.gain) == "number" then
				showPowerPopup(payload.gain)
			end
		elseif payload.type == "TreadmillLocked" then
			showToast(string.format("🔒 힘 %d 이상에서 탈 수 있어요!", payload.required or 0), Color3.fromRGB(255, 180, 110), 1.8)
		elseif payload.type == "HardModeChanged" then
			isHardMode = (payload.hardMode == true)
			updateModeVisual()
			showToast(
				if isHardMode then "🔥 하드 모드! (신화 알 확률 UP!)" else "🟢 일반 모드! (황금 알)",
				if isHardMode then Color3.fromRGB(255, 140, 100) else Color3.fromRGB(130, 255, 165),
				2.0
			)
		elseif payload.type == "EggHatched" then
			if typeof(payload.pets) == "table" then
				ownedPets = payload.pets
			end
			equippedPetId = payload.equippedPetId
			local spec = Config.PETS[payload.petId]
			if spec then
				playEggHatchSequence(payload.eggType or "황금 알", spec, payload.clearTime or 0)
			end
			renderPetBag()
		elseif payload.type == "InventoryUpdated" then
			if typeof(payload.pets) == "table" then
				ownedPets = payload.pets
			end
			equippedPetId = payload.equippedPetId
			renderPetBag()
		elseif payload.type == "ArenaReset" then
			currentRing = 0
			objDone = 0
			updateStatusLabels()
			if payload.reason == "fall" then
				showToast("💨 떨어졌어요! 로비에서 다시 도전!", Color3.fromRGB(255, 165, 130), 2.2)
			elseif payload.reason == "hazard" then
				showToast("💥 장애물에 맞았어요! 로비로 복귀!", Color3.fromRGB(255, 140, 140), 2.2)
			end
		end
	end)

	updateModeVisual()
	updateStatusLabels()
end

return HudController
