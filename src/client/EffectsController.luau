--!strict
-- 링 와장창 붕괴 연출, 사라지는 발판, 기믹/게이트 색상 갱신, 알 동상·벨트 애니메이션 모듈

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local EffectsController = {}

local localPlayer = Players.LocalPlayer

type SavedPartState = {
	transparency: number,
	canCollide: boolean,
	color: Color3,
}

type SavedGuiState = {
	enabled: boolean,
	text: string?,
	textColor: Color3?,
}

local function playSound(soundId: string)
	if soundId == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = 0.75
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

function EffectsController.start(notifyEvent: RemoteEvent)
	local debrisFolder = Workspace:FindFirstChild("ClientDebris")
	if not debrisFolder then
		local f = Instance.new("Folder")
		f.Name = "ClientDebris"
		f.Parent = Workspace
		debrisFolder = f
	end

	local savedParts: { [BasePart]: SavedPartState } = {}
	local savedGuis: { [BillboardGui]: SavedGuiState } = {}
	local collapsedRings: { [number]: boolean } = {}
	local disappearBusy: { [BasePart]: boolean } = {}
	local eggOrigins: { [BasePart]: Vector3 } = {}
	local beltParts: { BasePart } = {}

	local function cachePart(part: BasePart)
		if not savedParts[part] then
			savedParts[part] = {
				transparency = part.Transparency,
				canCollide = part.CanCollide,
				color = part.Color,
			}
		end
	end

	local function cacheGui(gui: BillboardGui)
		if not savedGuis[gui] then
			local label = gui:FindFirstChildOfClass("TextLabel")
			savedGuis[gui] = {
				enabled = gui.Enabled,
				text = if label then label.Text else nil,
				textColor = if label then label.TextColor3 else nil,
			}
		end
	end

	-- "와장창!" 링 붕괴 효과 (클라이언트 전용이라 아빠·아들이 서로 바닥을 깨지 않아요!)
	local function collapseRing(ringNum: number)
		if collapsedRings[ringNum] then
			return
		end
		collapsedRings[ringNum] = true

		local arena = Workspace:FindFirstChild("SpiralArena")
		local ringFolder = arena and arena:FindFirstChild("Ring_" .. tostring(ringNum))
		if not ringFolder then
			return
		end

		local center = Config.WORLD.ARENA_CENTER
		local spawnedDebris = 0
		local maxDebris = 38 -- 아이패드에서도 부드럽게 60fps 유지!

		for _, descendant in ipairs(ringFolder:GetDescendants()) do
			if descendant:IsA("BasePart") then
				cachePart(descendant)

				-- 파편 복제 (Floor_ 또는 Wall_ 우선)
				local shouldShatter = (
					string.sub(descendant.Name, 1, 6) == "Floor_"
					or string.sub(descendant.Name, 1, 5) == "Wall_"
				)
				if shouldShatter and spawnedDebris < maxDebris then
					spawnedDebris += 1
					local chunk = Instance.new("Part")
					chunk.Size = Vector3.new(
						math.min(descendant.Size.X, 7),
						math.min(descendant.Size.Y, 6),
						math.min(descendant.Size.Z, 8)
					)
					chunk.CFrame = descendant.CFrame
					chunk.Color = descendant.Color
					chunk.Material = descendant.Material
					chunk.Transparency = math.min(0.4, descendant.Transparency)
					chunk.Anchored = false
					chunk.CanCollide = false
					chunk.Parent = debrisFolder

					local outward = descendant.Position - center
					local dir = if outward.Magnitude > 0.1 then outward.Unit else Vector3.new(1, 0, 0)
					chunk.AssemblyLinearVelocity = dir * math.random(10, 26)
						+ Vector3.new(math.random(-6, 6), math.random(8, 22), math.random(-6, 6))
					chunk.AssemblyAngularVelocity = Vector3.new(
						math.random(-6, 6),
						math.random(-6, 6),
						math.random(-6, 6)
					)
					Debris:AddItem(chunk, 2.6)
				end

				descendant.Transparency = 1
				descendant.CanCollide = false
			elseif descendant:IsA("BillboardGui") then
				cacheGui(descendant)
				descendant.Enabled = false
			end
		end

		playSound(Config.SOUNDS.RING_COLLAPSE)
	end

	-- 모든 링 & 기믹/게이트 원상복구 (로비 복귀 / 재도전 시)
	local function restoreAllRings()
		table.clear(collapsedRings)
		for part, state in savedParts do
			if part.Parent then
				part.Transparency = state.transparency
				part.CanCollide = state.canCollide
				part.Color = state.color
			end
		end
		for gui, state in savedGuis do
			if gui.Parent then
				gui.Enabled = state.enabled
				local label = gui:FindFirstChildOfClass("TextLabel")
				if label and state.text then
					label.Text = state.text
				end
				if label and state.textColor then
					label.TextColor3 = state.textColor
				end
			end
		end
		debrisFolder:ClearAllChildren()
	end

	-- 클라이언트 전용 사라지는 발판 (훈련 보너스 + 펫 보너스 + 하드모드 패널티 즉시 반영!)
	local connectedDisappear: { [Instance]: boolean } = {}
	local function hookDisappear(instance: Instance)
		if not instance:IsA("BasePart") or connectedDisappear[instance] then
			return
		end
		connectedDisappear[instance] = true

		instance.Touched:Connect(function(hit: BasePart)
			local character = localPlayer.Character
			if not character or not hit:IsDescendantOf(character) then
				return
			end
			if disappearBusy[instance] or not instance.CanCollide then
				return
			end
			disappearBusy[instance] = true
			cachePart(instance)

			local fadeBonus = localPlayer:GetAttribute("FadeBonus")
			local hardMode = localPlayer:GetAttribute("HardMode")
			local bonusNum = if typeof(fadeBonus) == "number" then fadeBonus else 0
			local penalty = if hardMode == true then Config.DISAPPEAR.HARD_MODE_PENALTY else 0
			local fadeTime = math.max(
				Config.DISAPPEAR.MIN_FADE_TIME,
				Config.DISAPPEAR.BASE_FADE_TIME + bonusNum - penalty
			)

			local originalState = savedParts[instance]
			local tween = TweenService:Create(
				instance,
				TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Transparency = 0.88 }
			)
			tween:Play()
			task.wait(fadeTime)

			if not instance.Parent then
				disappearBusy[instance] = nil
				return
			end

			instance.Transparency = 1
			instance.CanCollide = false

			task.wait(Config.DISAPPEAR.RESPAWN_TIME)

			if instance.Parent then
				-- 이미 붕괴된 링이면 다시 켜지 않음
				local parentRing = instance.Parent
				local ringNum = if parentRing then tonumber(string.match(parentRing.Name, "^Ring_(%d+)$")) else nil
				if not (ringNum and collapsedRings[ringNum]) then
					instance.Transparency = if originalState then originalState.transparency else 0.25
					instance.CanCollide = true
				end
			end
			disappearBusy[instance] = nil
		end)
	end

	for _, inst in CollectionService:GetTagged(Config.TAGS.DISAPPEAR) do
		hookDisappear(inst)
	end
	CollectionService:GetInstanceAddedSignal(Config.TAGS.DISAPPEAR):Connect(hookDisappear)

	-- 중앙 알 동상 & 런닝머신 벨트 시각 효과 추적
	local function trackEgg(inst: Instance)
		if inst:IsA("BasePart") and not eggOrigins[inst] then
			eggOrigins[inst] = inst.Position
		end
	end
	for _, inst in CollectionService:GetTagged(Config.TAGS.EGG_STATUE) do
		trackEgg(inst)
	end
	CollectionService:GetInstanceAddedSignal(Config.TAGS.EGG_STATUE):Connect(trackEgg)

	for _, inst in CollectionService:GetTagged(Config.TAGS.TREADMILL_BELT) do
		if inst:IsA("BasePart") then
			table.insert(beltParts, inst)
		end
	end
	CollectionService:GetInstanceAddedSignal(Config.TAGS.TREADMILL_BELT):Connect(function(inst: Instance)
		if inst:IsA("BasePart") then
			table.insert(beltParts, inst)
		end
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		for egg, origin in eggOrigins do
			if egg.Parent then
				local bob = math.sin(elapsed * 2.2) * 0.65
				egg.CFrame = CFrame.new(origin + Vector3.new(0, bob, 0)) * CFrame.Angles(0, elapsed * 0.9, 0)
			end
		end
		for i, belt in ipairs(beltParts) do
			if belt.Parent then
				local rawSpeed = belt:GetAttribute("BeltSpeed")
				local spd = if typeof(rawSpeed) == "number" then rawSpeed else 16
				local pulse = 0.08 + 0.14 * (0.5 + 0.5 * math.sin(elapsed * (spd * 0.25) + i))
				belt.Transparency = pulse
			end
		end
	end)

	-- 서버 알림 수신 처리
	notifyEvent.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end

		if payload.type == "ObjectiveUpdated" then
			local objPart = payload.objPart
			if typeof(objPart) == "Instance" and objPart:IsA("BasePart") then
				cachePart(objPart)
				objPart.Color = Color3.fromRGB(70, 255, 130)
				local orb = objPart:FindFirstChild("Orb")
				if orb and orb:IsA("BasePart") then
					cachePart(orb)
					orb.Color = Color3.fromRGB(70, 255, 130)
					orb.Transparency = 0.65
				end
				local gui = objPart:FindFirstChildOfClass("BillboardGui")
				if gui then
					cacheGui(gui)
					local label = gui:FindFirstChildOfClass("TextLabel")
					if label then
						label.Text = "✅ 완료!"
						label.TextColor3 = Color3.fromRGB(130, 255, 165)
					end
				end
			end
			-- 해당 링의 게이트 문구 갱신 (0/3 -> 1/3 ...)
			local arena = Workspace:FindFirstChild("SpiralArena")
			local ringFolder = arena and arena:FindFirstChild("Ring_" .. tostring(payload.ring))
			local gate = ringFolder and ringFolder:FindFirstChild("RingGate_" .. tostring(payload.ring))
			if gate and gate:IsA("BasePart") then
				local gui = gate:FindFirstChildOfClass("BillboardGui")
				if gui then
					cacheGui(gui)
					local label = gui:FindFirstChildOfClass("TextLabel")
					if label then
						label.Text = string.format("🔒 기믹 %d/%d", payload.done or 0, payload.needed or 3)
					end
				end
			end
			playSound(Config.SOUNDS.OBJECTIVE)
		elseif payload.type == "GateUnlocked" then
			local arena = Workspace:FindFirstChild("SpiralArena")
			local ringFolder = arena and arena:FindFirstChild("Ring_" .. tostring(payload.ring))
			local gate = ringFolder and ringFolder:FindFirstChild("RingGate_" .. tostring(payload.ring))
			if gate and gate:IsA("BasePart") then
				cachePart(gate)
				gate.Color = Color3.fromRGB(65, 255, 145)
				gate.Transparency = 0.1
				local gui = gate:FindFirstChildOfClass("BillboardGui")
				if gui then
					cacheGui(gui)
					local label = gui:FindFirstChildOfClass("TextLabel")
					if label then
						label.Text = if payload.ring == Config.TOTAL_RINGS
							then "🥚 OPEN! 황금 알!"
							else "🌀 OPEN! 다음 링!"
						label.TextColor3 = Color3.fromRGB(165, 255, 195)
					end
				end
			end
		elseif payload.type == "RingCleared" then
			local cleared = payload.clearedRing
			if typeof(cleared) == "number" then
				collapseRing(cleared)
			end
		elseif payload.type == "ShieldBlocked" then
			local character = localPlayer.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local vel = hrp.AssemblyLinearVelocity
				hrp.AssemblyLinearVelocity = Vector3.new(vel.X, 48, vel.Z)
			end
			playSound(Config.SOUNDS.SHIELD)
		elseif payload.type == "EggHatched" then
			playSound(Config.SOUNDS.EGG_HATCH)
		elseif payload.type == "ArenaReset" then
			restoreAllRings()
		end
	end)
end

return EffectsController
