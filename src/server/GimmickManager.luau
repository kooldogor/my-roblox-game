--!strict
-- CollectionService 태그 기반 원형 7링 기믹·움직이는 발판·회전 레이저 서버 컨트롤러

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local GimmickManager = {}

type MovingData = {
	part: BasePart,
	originPos: Vector3,
	originRot: CFrame,
	offset: Vector3,
	speed: number,
	phase: number,
}

type SpinnerData = {
	part: BasePart,
	orbitRadius: number,
	spinSpeed: number,
	startAngle: number,
	orbitY: number,
}

local function getPlayerFromHit(hit: BasePart): Player?
	local character = hit.Parent
	if not character then
		return nil
	end
	return Players:GetPlayerFromCharacter(character)
end

local function bindTag(
	tagName: string,
	onAdded: (instance: Instance) -> (),
	onRemoved: ((instance: Instance) -> ())?
)
	for _, instance in CollectionService:GetTagged(tagName) do
		onAdded(instance)
	end
	CollectionService:GetInstanceAddedSignal(tagName):Connect(onAdded)
	if onRemoved then
		CollectionService:GetInstanceRemovedSignal(tagName):Connect(onRemoved)
	end
end

function GimmickManager.start(playerManager: any)
	local connectedTouch: { [Instance]: boolean } = {}
	local movingParts: { [BasePart]: MovingData } = {}
	local spinners: { [BasePart]: SpinnerData } = {}

	-- 1) 경기장 출발 트리거
	bindTag(Config.TAGS.START_TRIGGER, function(instance: Instance)
		if not instance:IsA("BasePart") or connectedTouch[instance] then
			return
		end
		connectedTouch[instance] = true
		instance.Touched:Connect(function(hit: BasePart)
			local player = getPlayerFromHit(hit)
			if player then
				playerManager.enterArena(player)
			end
		end)
	end)

	-- 2) 링 필수 기믹 (스위치 / 열쇠 / 배터리 / 순서 스위치)
	bindTag(Config.TAGS.OBJECTIVE, function(instance: Instance)
		if not instance:IsA("BasePart") or connectedTouch[instance] then
			return
		end
		connectedTouch[instance] = true
		instance.Touched:Connect(function(hit: BasePart)
			local player = getPlayerFromHit(hit)
			if not player then
				return
			end
			local rawRing = instance:GetAttribute("RingNumber")
			local rawIdx = instance:GetAttribute("ObjectiveIndex")
			local rawOrdered = instance:GetAttribute("Ordered")
			local ringNum = if typeof(rawRing) == "number" then rawRing else 1
			local objIdx = if typeof(rawIdx) == "number" then rawIdx else 1
			local ordered = if typeof(rawOrdered) == "boolean" then rawOrdered else false
			playerManager.onObjectiveTouched(player, instance, ringNum, objIdx, ordered)
		end)
	end)

	-- 3) 안쪽 링 이동 게이트
	bindTag(Config.TAGS.RING_GATE, function(instance: Instance)
		if not instance:IsA("BasePart") or connectedTouch[instance] then
			return
		end
		connectedTouch[instance] = true
		instance.Touched:Connect(function(hit: BasePart)
			local player = getPlayerFromHit(hit)
			if not player then
				return
			end
			local rawRing = instance:GetAttribute("RingNumber")
			local ringNum = if typeof(rawRing) == "number" then rawRing else 1
			playerManager.onRingGateTouched(player, ringNum)
		end)
	end)

	-- 4) 위험 장애물 (용암 허들 / 레이저 / 범퍼)
	local killConnected: { [Instance]: boolean } = {}
	bindTag(Config.TAGS.KILL, function(instance: Instance)
		if not instance:IsA("BasePart") or killConnected[instance] then
			return
		end
		killConnected[instance] = true
		instance.Touched:Connect(function(hit: BasePart)
			local player = getPlayerFromHit(hit)
			if player then
				playerManager.onHazardHit(player)
			end
		end)
	end)

	-- 5) 움직이는 발판 & 왕복 범퍼
	bindTag(Config.TAGS.MOVING, function(instance: Instance)
		if not instance:IsA("BasePart") then
			return
		end
		local rawOffset = instance:GetAttribute("MoveOffset")
		local rawSpeed = instance:GetAttribute("MoveSpeed")
		local rawPhase = instance:GetAttribute("MovePhase")
		movingParts[instance] = {
			part = instance,
			originPos = instance.Position,
			originRot = instance.CFrame.Rotation,
			offset = if typeof(rawOffset) == "Vector3" then rawOffset else Vector3.new(0, 2, 0),
			speed = if typeof(rawSpeed) == "number" then rawSpeed else 1.6,
			phase = if typeof(rawPhase) == "number" then rawPhase else 0,
		}
	end, function(instance: Instance)
		if instance:IsA("BasePart") then
			movingParts[instance] = nil
		end
	end)

	-- 6) 원형 레인을 휩쓰는 회전 레이저 빔
	bindTag(Config.TAGS.SPINNER, function(instance: Instance)
		if not instance:IsA("BasePart") then
			return
		end
		if not CollectionService:HasTag(instance, Config.TAGS.KILL) then
			CollectionService:AddTag(instance, Config.TAGS.KILL)
		end
		local rawRadius = instance:GetAttribute("OrbitRadius")
		local rawSpeed = instance:GetAttribute("SpinSpeed")
		local rawStart = instance:GetAttribute("StartAngle")
		local rawY = instance:GetAttribute("OrbitY")
		spinners[instance] = {
			part = instance,
			orbitRadius = if typeof(rawRadius) == "number" then rawRadius else 58,
			spinSpeed = if typeof(rawSpeed) == "number" then rawSpeed else 0.55,
			startAngle = if typeof(rawStart) == "number" then rawStart else 0,
			orbitY = if typeof(rawY) == "number" then rawY else 1.2,
		}
	end, function(instance: Instance)
		if instance:IsA("BasePart") then
			spinners[instance] = nil
		end
	end)

	local center = Config.WORLD.ARENA_CENTER
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt

		for part, data in movingParts do
			if not part.Parent then
				movingParts[part] = nil
				continue
			end
			local prevPos = part.Position
			local nextPos = data.originPos + data.offset * math.sin(elapsed * data.speed + data.phase)
			if dt > 0 then
				part.AssemblyLinearVelocity = (nextPos - prevPos) / dt
			end
			part.CFrame = CFrame.new(nextPos) * data.originRot
		end

		for part, data in spinners do
			if not part.Parent then
				spinners[part] = nil
				continue
			end
			local theta = data.startAngle + elapsed * data.spinSpeed
			local radial = Vector3.new(math.sin(theta), 0, math.cos(theta))
			local tangent = Vector3.new(math.cos(theta), 0, -math.sin(theta))
			local pos = center + radial * data.orbitRadius + Vector3.new(0, data.orbitY, 0)
			part.CFrame = CFrame.lookAt(pos, pos + tangent)
		end
	end)
end

return GimmickManager
