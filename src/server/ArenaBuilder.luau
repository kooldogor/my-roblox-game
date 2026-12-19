--!strict
-- 원형 7링 경기장, 로비 런닝머신 4대, 중앙 황금 알 제단을 자동 생성하는 모듈

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local ArenaBuilder = {}

local CIRCLE_NUMS = { "①", "②", "③", "④", "⑤" }

type PartProps = {
	Name: string?,
	Size: Vector3,
	Position: Vector3?,
	CFrame: CFrame?,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CanCollide: boolean?,
	Transparency: number?,
}

local function makePart(parent: Instance, props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Size = props.Size
	if props.CFrame then
		part.CFrame = props.CFrame
	elseif props.Position then
		part.Position = props.Position
	end
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Shape = props.Shape or Enum.PartType.Block
	part.Anchored = true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.Transparency = props.Transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function addBillboard(part: BasePart, text: string, color: Color3, offsetY: number?, width: number?, height: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SignGui"
	gui.Size = UDim2.new(0, width or 220, 0, height or 54)
	gui.StudsOffset = Vector3.new(0, offsetY or 4.5, 0)
	gui.MaxDistance = 140
	gui.AlwaysOnTop = false
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.Name = "TextLabel"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = Color3.fromRGB(18, 22, 32)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = gui
	return gui
end

local function addConfettiEmitter(parent: Instance, color: Color3, size: number?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(color, Color3.fromRGB(255, 255, 255))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size or 1.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Speed = NumberRange.new(14, 28)
	emitter.SpreadAngle = Vector2.new(85, 85)
	emitter.Lifetime = NumberRange.new(0.7, 1.5)
	emitter.Rate = 25
	emitter.Parent = parent
	return emitter
end

local function buildLobbyZone(arena: Folder)
	local lobby = Instance.new("Folder")
	lobby.Name = "LobbyZone"
	lobby.Parent = arena

	-- 로비 런닝머신 4대 (뒤쪽 Z = 19)
	for _, spec in ipairs(Config.TREADMILLS) do
		local tmFolder = Instance.new("Folder")
		tmFolder.Name = "Treadmill_" .. spec.id
		tmFolder.Parent = lobby

		local basePos = Vector3.new(spec.posX, 0.25, 19)

		-- 본체 프레임
		makePart(tmFolder, {
			Name = "Frame",
			Size = Vector3.new(7.4, 0.6, 10.6),
			Position = Vector3.new(spec.posX, 0.2, 19),
			Color = Color3.fromRGB(48, 56, 72),
			Material = Enum.Material.Metal,
		})

		-- 움직이는 느낌의 네온 벨트
		local belt = makePart(tmFolder, {
			Name = "Belt_" .. spec.id,
			Size = Vector3.new(5.6, 0.5, 9.2),
			Position = basePos + Vector3.new(0, 0.35, 0),
			Color = spec.color,
			Material = Enum.Material.Neon,
		})
		belt:SetAttribute("TreadmillId", spec.id)
		belt:SetAttribute("BeltSpeed", spec.speedDisplay)
		belt:SetAttribute("RequiredPower", spec.requiredPower)
		belt:SetAttribute("PowerPerSec", spec.powerPerSec)
		belt:SetAttribute("TreadmillName", spec.name)
		CollectionService:AddTag(belt, Config.TAGS.TREADMILL_BELT)

		-- 벨트 줄무늬 장식
		for _, dz in ipairs({ -3, -1, 1, 3 }) do
			makePart(tmFolder, {
				Name = "Stripe",
				Size = Vector3.new(5.2, 0.12, 0.45),
				Position = basePos + Vector3.new(0, 0.62, dz),
				Color = Color3.fromRGB(255, 255, 255),
				Transparency = 0.35,
				CanCollide = false,
			})
		end

		-- 양쪽 손잡이 기둥 & 콘솔
		for _, side in ipairs({ -3.2, 3.2 }) do
			makePart(tmFolder, {
				Name = "RailPost",
				Size = Vector3.new(0.6, 4.2, 0.6),
				Position = Vector3.new(spec.posX + side, 2.2, 23.4),
				Color = Color3.fromRGB(60, 68, 86),
				Material = Enum.Material.Metal,
			})
			makePart(tmFolder, {
				Name = "RailBar",
				Size = Vector3.new(0.5, 0.5, 5.2),
				Position = Vector3.new(spec.posX + side, 3.6, 20.8),
				Color = Color3.fromRGB(90, 100, 120),
				Material = Enum.Material.Metal,
			})
		end

		local console = makePart(tmFolder, {
			Name = "Console",
			Size = Vector3.new(6.8, 1.8, 0.8),
			Position = Vector3.new(spec.posX, 4.2, 23.4),
			Color = Color3.fromRGB(32, 38, 52),
			Material = Enum.Material.SmoothPlastic,
		})

		local reqText = if spec.requiredPower > 0 then string.format("\n🔒 필요 힘 %d", spec.requiredPower) else "\n✅ 누구나!"
		addBillboard(
			console,
			string.format("%s\n+%d 힘/초%s", spec.name, spec.powerPerSec, reqText),
			spec.color,
			3.2,
			200,
			74
		)
	end

	-- 안내 간판 (로비 중앙 위쪽)
	local lobbySign = makePart(lobby, {
		Name = "LobbyInfoSign",
		Size = Vector3.new(12, 1.2, 1.2),
		Position = Vector3.new(0, 7.5, 25),
		Color = Color3.fromRGB(255, 220, 80),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	addBillboard(lobbySign, "🏃 런닝머신으로 힘을 모아 7링 중앙의 황금 알을 차지하세요!", Color3.fromRGB(255, 245, 160), 2.5, 380, 62)

	-- 출발 다리 (Lobby Z = -16 <-> Ring 1 outer edge Z = -24.5)
	makePart(lobby, {
		Name = "StartBridge",
		Size = Vector3.new(14, 2, 12),
		Position = Vector3.new(0, -1, -20.5),
		Color = Color3.fromRGB(95, 115, 145),
	})

	-- 출발 아치 + StartTrigger
	makePart(lobby, {
		Name = "StartArchL",
		Size = Vector3.new(1.8, 10, 1.8),
		Position = Vector3.new(-6.8, 5, -24.5),
		Color = Color3.fromRGB(80, 215, 115),
	})
	makePart(lobby, {
		Name = "StartArchR",
		Size = Vector3.new(1.8, 10, 1.8),
		Position = Vector3.new(6.8, 5, -24.5),
		Color = Color3.fromRGB(80, 215, 115),
	})
	local topBar = makePart(lobby, {
		Name = "StartArchTop",
		Size = Vector3.new(15.4, 2, 2),
		Position = Vector3.new(0, 10.2, -24.5),
		Color = Color3.fromRGB(255, 220, 75),
		Material = Enum.Material.Neon,
	})
	addBillboard(topBar, "🌀 7링 원형 경기장 출발!", Color3.fromRGB(255, 255, 255), 3.6, 300, 56)

	local startTrigger = makePart(lobby, {
		Name = "StartTrigger",
		Size = Vector3.new(13, 0.8, 6),
		Position = Vector3.new(0, 0.4, -24.5),
		Color = Color3.fromRGB(95, 255, 145),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
	})
	CollectionService:AddTag(startTrigger, Config.TAGS.START_TRIGGER)
end

local function isSafeSegmentIndex(i: number, segments: number): boolean
	local quarters = {
		0,
		math.floor(segments * 0.25),
		math.floor(segments * 0.5),
		math.floor(segments * 0.75),
	}
	for _, q in ipairs(quarters) do
		local diff = math.abs((i - 1) - q)
		diff = math.min(diff, segments - diff)
		if diff <= 1 then
			return true
		end
	end
	return false
end

local function buildRing(arena: Folder, r: Config.RingSpec)
	local center = Config.WORLD.ARENA_CENTER
	local ringFolder = Instance.new("Folder")
	ringFolder.Name = "Ring_" .. tostring(r.index)
	ringFolder.Parent = arena

	local barrierFolder = Instance.new("Folder")
	barrierFolder.Name = "Barrier"
	barrierFolder.Parent = ringFolder

	local segLength = 2 * r.radius * math.sin(math.pi / r.segments) + 1.5
	local barrierRadius = r.radius - r.width / 2 - 1.2
	local barrierSegLen = 2 * barrierRadius * math.sin(math.pi / r.segments) + 1.1

	for i = 1, r.segments do
		local theta = (i - 1) * (2 * math.pi / r.segments)
		local radial = Vector3.new(math.sin(theta), 0, math.cos(theta))
		local tangent = Vector3.new(math.cos(theta), 0, -math.sin(theta))
		local pos = center + radial * r.radius + Vector3.new(0, -1, 0)
		local cf = CFrame.lookAt(pos, pos + tangent)
		local safe = isSafeSegmentIndex(i, r.segments)

		-- 링별 특수 발판 패턴
		local segSize = Vector3.new(r.width, 2, segLength)
		local segColor = r.color
		local segMaterial = Enum.Material.SmoothPlastic
		local isDisappear = false
		local isMoving = false

		if not safe then
			if r.index == 2 and (i == 5 or i == 13 or i == 21) then
				-- 점프 갭: 구간 길이를 줄여 깔끔한 6~7스터드 점프 생성
				segSize = Vector3.new(r.width, 2, segLength * 0.42)
			elseif r.index == 3 and (i % 2 == 0) then
				isDisappear = true
			elseif r.index == 5 and (i % 3 == 0) then
				isMoving = true
			elseif r.index == 6 then
				if i == 4 or i == 14 then
					segSize = Vector3.new(r.width, 2, segLength * 0.45)
				elseif i % 2 == 0 then
					isDisappear = true
				end
			elseif r.index == 7 then
				if i == 3 or i == 12 then
					segSize = Vector3.new(r.width, 2, segLength * 0.46)
				elseif i % 2 == 0 then
					isDisappear = true
				end
			end
		end

		if isDisappear then
			segColor = Color3.fromRGB(195, 130, 255)
			segMaterial = Enum.Material.Neon
		elseif isMoving then
			segColor = Color3.fromRGB(70, 225, 255)
		end

		local segment = makePart(ringFolder, {
			Name = string.format("Floor_%d_%d", r.index, i),
			Size = segSize,
			CFrame = cf,
			Color = segColor,
			Material = segMaterial,
			Transparency = if isDisappear then 0.25 else 0,
		})

		if isDisappear then
			CollectionService:AddTag(segment, Config.TAGS.DISAPPEAR)
		end
		if isMoving then
			segment:SetAttribute("MoveOffset", Vector3.new(0, 2.2, 0))
			segment:SetAttribute("MoveSpeed", 1.7)
			segment:SetAttribute("MovePhase", i * 0.9)
			CollectionService:AddTag(segment, Config.TAGS.MOVING)
		end

		-- 진행 방향 안내 화살표 느낌의 바 (4칸마다)
		if i % 4 == 1 then
			local arrowPos = center + radial * r.radius + Vector3.new(0, 0.08, 0)
			makePart(ringFolder, {
				Name = "DirGuide",
				Size = Vector3.new(math.max(1.2, r.width * 0.38), 0.14, 0.7),
				CFrame = CFrame.lookAt(arrowPos, arrowPos + tangent),
				Color = Color3.fromRGB(255, 255, 255),
				Material = Enum.Material.Neon,
				Transparency = 0.4,
				CanCollide = false,
			})
		end

		-- 안쪽 에너지 벽 (해당 링 클리어 시 함께 와장창 붕괴!)
		local wallPos = center + radial * barrierRadius + Vector3.new(0, 6, 0)
		makePart(barrierFolder, {
			Name = string.format("Wall_%d_%d", r.index, i),
			Size = Vector3.new(0.8, 12, barrierSegLen),
			CFrame = CFrame.lookAt(wallPos, wallPos + tangent),
			Color = r.color,
			Material = Enum.Material.ForceField,
			Transparency = 0.72,
			CanCollide = true,
		})
	end

	-- 링별 장애물 기믹 (속도가 아니라 타이밍·정밀 컨트롤로 난이도 상승!)
	if r.index == 1 then
		-- 낮은 용암 허들 4개
		for _, frac in ipairs({ 0.125, 0.375, 0.625, 0.875 }) do
			local th = frac * math.pi * 2
			local radial = Vector3.new(math.sin(th), 0, math.cos(th))
			local tangent = Vector3.new(math.cos(th), 0, -math.sin(th))
			local hPos = center + radial * r.radius + Vector3.new(0, 0.55, 0)
			local hurdle = makePart(ringFolder, {
				Name = "LavaHurdle",
				Size = Vector3.new(r.width + 0.4, 1.1, 1.6),
				CFrame = CFrame.lookAt(hPos, hPos + tangent),
				Color = Color3.fromRGB(255, 55, 45),
				Material = Enum.Material.Neon,
			})
			CollectionService:AddTag(hurdle, Config.TAGS.KILL)
		end
	elseif r.index == 2 then
		-- 약간 높은 용암 허들 3개
		for _, frac in ipairs({ 0.125, 0.375, 0.625 }) do
			local th = frac * math.pi * 2
			local radial = Vector3.new(math.sin(th), 0, math.cos(th))
			local tangent = Vector3.new(math.cos(th), 0, -math.sin(th))
			local hPos = center + radial * r.radius + Vector3.new(0, 0.65, 0)
			local hurdle = makePart(ringFolder, {
				Name = "LavaHurdle",
				Size = Vector3.new(r.width + 0.4, 1.3, 1.8),
				CFrame = CFrame.lookAt(hPos, hPos + tangent),
				Color = Color3.fromRGB(255, 55, 45),
				Material = Enum.Material.Neon,
			})
			CollectionService:AddTag(hurdle, Config.TAGS.KILL)
		end
	elseif r.index == 4 then
		-- 레인을 휩쓰는 회전 레이저 빔 3개
		for i = 1, 3 do
			local laser = makePart(ringFolder, {
				Name = "SweepingLaser_" .. tostring(i),
				Size = Vector3.new(r.width + 1.4, 1.0, 1.0),
				Position = center + Vector3.new(0, 1.2, r.radius),
				Color = Color3.fromRGB(255, 45, 45),
				Material = Enum.Material.Neon,
			})
			laser:SetAttribute("OrbitRadius", r.radius)
			laser:SetAttribute("SpinSpeed", 0.55)
			laser:SetAttribute("StartAngle", (i - 1) * (math.pi * 2 / 3))
			laser:SetAttribute("OrbitY", 1.2)
			CollectionService:AddTag(laser, Config.TAGS.SPINNER)
			CollectionService:AddTag(laser, Config.TAGS.KILL)
		end
	elseif r.index == 5 then
		-- 안팎으로 왕복하는 위험 범퍼 3개
		for i, frac in ipairs({ 0.14, 0.42, 0.80 }) do
			local th = frac * math.pi * 2
			local radial = Vector3.new(math.sin(th), 0, math.cos(th))
			local tangent = Vector3.new(math.cos(th), 0, -math.sin(th))
			local bPos = center + radial * r.radius + Vector3.new(0, 1.15, 0)
			local bumper = makePart(ringFolder, {
				Name = "HazardBumper_" .. tostring(i),
				Size = Vector3.new(3.2, 2.3, 2.2),
				CFrame = CFrame.lookAt(bPos, bPos + tangent),
				Color = Color3.fromRGB(255, 50, 75),
				Material = Enum.Material.Neon,
			})
			bumper:SetAttribute("MoveOffset", radial * (r.width * 0.42))
			bumper:SetAttribute("MoveSpeed", 2.1)
			bumper:SetAttribute("MovePhase", i * 1.4)
			CollectionService:AddTag(bumper, Config.TAGS.MOVING)
			CollectionService:AddTag(bumper, Config.TAGS.KILL)
		end
	elseif r.index == 6 then
		-- 반대 방향 회전 레이저 2개
		for i = 1, 2 do
			local laser = makePart(ringFolder, {
				Name = "SweepingLaser_" .. tostring(i),
				Size = Vector3.new(r.width + 1.4, 1.0, 1.0),
				Position = center + Vector3.new(0, 1.2, r.radius),
				Color = Color3.fromRGB(255, 40, 120),
				Material = Enum.Material.Neon,
			})
			laser:SetAttribute("OrbitRadius", r.radius)
			laser:SetAttribute("SpinSpeed", -0.72)
			laser:SetAttribute("StartAngle", (i - 1) * math.pi)
			laser:SetAttribute("OrbitY", 1.2)
			CollectionService:AddTag(laser, Config.TAGS.SPINNER)
			CollectionService:AddTag(laser, Config.TAGS.KILL)
		end
	elseif r.index == 7 then
		-- 파이널: 양방향 교차 회전 레이저!
		local configs = {
			{ speed = 0.85, angle = 0, color = Color3.fromRGB(255, 40, 40) },
			{ speed = -0.68, angle = math.pi, color = Color3.fromRGB(255, 110, 30) },
		}
		for i, lInfo in ipairs(configs) do
			local laser = makePart(ringFolder, {
				Name = "DualLaser_" .. tostring(i),
				Size = Vector3.new(r.width + 1.8, 1.0, 1.0),
				Position = center + Vector3.new(0, 1.2, r.radius),
				Color = lInfo.color,
				Material = Enum.Material.Neon,
			})
			laser:SetAttribute("OrbitRadius", r.radius)
			laser:SetAttribute("SpinSpeed", lInfo.speed)
			laser:SetAttribute("StartAngle", lInfo.angle)
			laser:SetAttribute("OrbitY", 1.2)
			CollectionService:AddTag(laser, Config.TAGS.SPINNER)
			CollectionService:AddTag(laser, Config.TAGS.KILL)
		end
	end

	-- 필수 기믹 목표 3개 (pi/2, pi, 3*pi/2 위치)
	local objAngles = { math.pi * 0.5, math.pi, math.pi * 1.5 }
	for idx, th in ipairs(objAngles) do
		local radial = Vector3.new(math.sin(th), 0, math.cos(th))
		local objPos = center + radial * r.radius + Vector3.new(0, 0.4, 0)
		local padSize = math.max(3.6, math.min(5.2, r.width * 0.72))

		local pad = makePart(ringFolder, {
			Name = string.format("Objective_%d_%d", r.index, idx),
			Size = Vector3.new(padSize, 0.8, padSize),
			Position = objPos,
			Color = Color3.fromRGB(255, 165, 45),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		pad:SetAttribute("RingNumber", r.index)
		pad:SetAttribute("ObjectiveIndex", idx)
		pad:SetAttribute("Ordered", r.ordered)
		CollectionService:AddTag(pad, Config.TAGS.OBJECTIVE)

		local orb = makePart(ringFolder, {
			Name = "Orb",
			Size = Vector3.new(2.0, 2.0, 2.0),
			Position = objPos + Vector3.new(0, 2.8, 0),
			Color = Color3.fromRGB(255, 225, 70),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
		})
		orb.Parent = pad

		local labelText = if r.ordered
			then string.format("%s %d번 %s", CIRCLE_NUMS[idx] or tostring(idx), idx, r.objectiveLabel)
			else string.format("🎯 %s %d", r.objectiveLabel, idx)
		addBillboard(pad, labelText, Color3.fromRGB(255, 240, 120), 5.2, 210, 50)
	end

	-- 안쪽 링 진입 게이트 (theta = 0, 기믹 3/3 완료 시 열림!)
	local gatePos = center + Vector3.new(0, 3.5, r.radius - r.width * 0.5 + 1.8)
	local gate = makePart(ringFolder, {
		Name = "RingGate_" .. tostring(r.index),
		Size = Vector3.new(6.2, 7.2, 1.8),
		Position = gatePos,
		Color = Color3.fromRGB(255, 65, 75),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
	})
	gate:SetAttribute("RingNumber", r.index)
	CollectionService:AddTag(gate, Config.TAGS.RING_GATE)
	addBillboard(gate, string.format("🔒 기믹 0/%d", r.objectiveCount), Color3.fromRGB(255, 165, 165), 5.4, 240, 54)
end

local function buildCenterEggAltar(arena: Folder)
	local center = Config.WORLD.ARENA_CENTER
	local altarFolder = Instance.new("Folder")
	altarFolder.Name = "EggAltar"
	altarFolder.Parent = arena

	-- 원형 제단 바닥 (Cylinder 축은 로컬 X이므로 Z축 90° 회전 -> 평평한 원판!)
	makePart(altarFolder, {
		Name = "AltarFloor",
		Size = Vector3.new(2, 32, 32),
		CFrame = CFrame.new(center + Vector3.new(0, -1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(250, 248, 255),
		Shape = Enum.PartType.Cylinder,
	})
	makePart(altarFolder, {
		Name = "AltarTrim",
		Size = Vector3.new(0.8, 33.4, 33.4),
		CFrame = CFrame.new(center + Vector3.new(0, -0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 215, 55),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})

	-- 황금 받침대
	makePart(altarFolder, {
		Name = "EggPedestal",
		Size = Vector3.new(3, 12, 12),
		CFrame = CFrame.new(center + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 195, 45),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Cylinder,
	})

	-- 거대한 황금 알 동상
	local egg = makePart(altarFolder, {
		Name = "GoldenEggStatue",
		Size = Vector3.new(6.2, 8.6, 6.2),
		Position = center + Vector3.new(0, 7.2, 0),
		Color = Color3.fromRGB(255, 225, 65),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
	})
	CollectionService:AddTag(egg, Config.TAGS.EGG_STATUE)

	addBillboard(egg, "🥚 7링 완주 보상: 황금 알!", Color3.fromRGB(255, 245, 130), 6.2, 290, 58)
	addConfettiEmitter(egg, Color3.fromRGB(255, 215, 55), 1.4)
	addConfettiEmitter(egg, Color3.fromRGB(90, 210, 255), 1.2)
	addConfettiEmitter(egg, Color3.fromRGB(255, 100, 180), 1.1)
end

function ArenaBuilder.build()
	if Config.HIDE_DEFAULT_BASEPLATE then
		local baseplate = Workspace:FindFirstChild("Baseplate")
		if baseplate and baseplate:IsA("BasePart") then
			baseplate:Destroy()
		end
	end

	if not Config.AUTO_BUILD_ARENA then
		return
	end
	if Workspace:FindFirstChild("SpiralArena") then
		return
	end

	local arena = Instance.new("Folder")
	arena.Name = "SpiralArena"
	arena.Parent = Workspace

	buildLobbyZone(arena)
	for _, r in ipairs(Config.RINGS) do
		buildRing(arena, r)
	end
	buildCenterEggAltar(arena)
end

return ArenaBuilder
