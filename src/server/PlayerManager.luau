--!strict
-- 플레이어 상태, 런닝머신 훈련, 7링 진행, 알 부화, 펫 장착/능력치 관리 모듈

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local PlayerManager = {}

type PlayerState = {
	inArena: boolean,
	currentRing: number,
	completedObjectives: { [number]: boolean },
	shields: number,
	shieldIframeUntil: number,
	hardMode: boolean,
	pets: { string },
	equippedPetId: string?,
	runStartTime: number,
	warnCooldown: number,
}

local playerStates: { [Player]: PlayerState } = {}
local notifyEvent: RemoteEvent
local requestEvent: RemoteEvent
local initialized = false

local function getOrCreateRemotes(): (RemoteEvent, RemoteEvent)
	local folder = ReplicatedStorage:FindFirstChild(Config.REMOTES.FOLDER)
	if not folder then
		local newFolder = Instance.new("Folder")
		newFolder.Name = Config.REMOTES.FOLDER
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end

	local notify = folder:FindFirstChild(Config.REMOTES.NOTIFY_CLIENT)
	if not notify then
		local newNotify = Instance.new("RemoteEvent")
		newNotify.Name = Config.REMOTES.NOTIFY_CLIENT
		newNotify.Parent = folder
		notify = newNotify
	end

	local request = folder:FindFirstChild(Config.REMOTES.REQUEST_ACTION)
	if not request then
		local newRequest = Instance.new("RemoteEvent")
		newRequest.Name = Config.REMOTES.REQUEST_ACTION
		newRequest.Parent = folder
		request = newRequest
	end

	return notify :: RemoteEvent, request :: RemoteEvent
end

local function getLeaderstats(player: Player): (IntValue?, IntValue?, IntValue?)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return nil, nil, nil
	end
	return ls:FindFirstChild("Power") :: IntValue?,
		ls:FindFirstChild("Wins") :: IntValue?,
		ls:FindFirstChild("BestRing") :: IntValue?
end

local function countMap(t: { [number]: boolean }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function hasPet(state: PlayerState, petId: string): boolean
	for _, owned in ipairs(state.pets) do
		if owned == petId then
			return true
		end
	end
	return false
end

local function rollEggPet(hardMode: boolean): Config.PetSpec
	local pool = if hardMode then Config.EGG_POOLS.HARD else Config.EGG_POOLS.NORMAL
	local totalWeight = 0
	for _, entry in ipairs(pool) do
		totalWeight += entry.weight
	end
	local roll = math.random() * totalWeight
	local acc = 0
	for _, entry in ipairs(pool) do
		acc += entry.weight
		if roll <= acc then
			return Config.PETS[entry.id]
		end
	end
	return Config.PETS[pool[1].id]
end

local function teleportCharacter(character: Model, targetPos: Vector3, lookAtPos: Vector3?)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local cf = if lookAtPos then CFrame.lookAt(targetPos, lookAtPos) else CFrame.new(targetPos)
	character:PivotTo(cf)
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
end

local function applyPlayerStats(player: Player)
	local state = playerStates[player]
	local powerVal = getLeaderstats(player)
	if not state or not powerVal then
		return
	end

	local trainBonus = Config.getTrainingBonuses(powerVal.Value)
	local pet = if state.equippedPetId then Config.PETS[state.equippedPetId] else nil

	local speedBonus = trainBonus.speedBonus + (if pet then pet.speedBonus else 0)
	local jumpBonus = trainBonus.jumpBonus + (if pet then pet.jumpBonus else 0)
	local fadeBonus = trainBonus.fadeBonus + (if pet then pet.fadeBonus else 0)

	player:SetAttribute("FadeBonus", fadeBonus)
	player:SetAttribute("HardMode", state.hardMode)
	player:SetAttribute("EquippedPet", state.equippedPetId or "")
	player:SetAttribute("Shields", state.shields)
	player:SetAttribute("TrainingLevel", trainBonus.level)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.UseJumpPower = true
		humanoid.WalkSpeed = Config.PLAYER.BASE_WALK_SPEED + speedBonus
		humanoid.JumpPower = Config.PLAYER.BASE_JUMP_POWER + jumpBonus
	end
end

local function setupCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local hrp = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not hrp then
		return
	end

	RunService.Heartbeat:Wait()
	if not character.Parent then
		return
	end

	applyPlayerStats(player)
	local state = playerStates[player]
	if state and state.inArena then
		PlayerManager.returnToLobby(player, "respawn")
	end
end

local function setupPlayer(player: Player)
	if playerStates[player] then
		return
	end

	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		ls = folder
	end

	if not ls:FindFirstChild("Power") then
		local v = Instance.new("IntValue")
		v.Name = "Power"
		v.Value = 0
		v.Parent = ls
	end
	if not ls:FindFirstChild("Wins") then
		local v = Instance.new("IntValue")
		v.Name = "Wins"
		v.Value = 0
		v.Parent = ls
	end
	if not ls:FindFirstChild("BestRing") then
		local v = Instance.new("IntValue")
		v.Name = "BestRing"
		v.Value = 0
		v.Parent = ls
	end

	playerStates[player] = {
		inArena = false,
		currentRing = 0,
		completedObjectives = {},
		shields = 0,
		shieldIframeUntil = 0,
		hardMode = false,
		pets = {},
		equippedPetId = nil,
		runStartTime = 0,
		warnCooldown = 0,
	}

	applyPlayerStats(player)

	player.CharacterAdded:Connect(function(character: Model)
		setupCharacter(player, character)
	end)
	if player.Character then
		task.spawn(setupCharacter, player, player.Character)
	end
end

function PlayerManager.returnToLobby(player: Player, reason: string?)
	local state = playerStates[player]
	if not state then
		return
	end

	state.inArena = false
	state.currentRing = 0
	state.completedObjectives = {}
	state.shields = 0
	state.shieldIframeUntil = 0

	applyPlayerStats(player)

	local character = player.Character
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			teleportCharacter(character, Config.WORLD.LOBBY_SPAWN, Vector3.new(0, 4, -24))
		else
			player:LoadCharacter()
		end
	end

	notifyEvent:FireClient(player, {
		type = "ArenaReset",
		reason = reason or "manual",
	})
end

function PlayerManager.enterArena(player: Player)
	local state = playerStates[player]
	if not state or state.inArena then
		return
	end

	local pet = if state.equippedPetId then Config.PETS[state.equippedPetId] else nil
	state.inArena = true
	state.currentRing = 1
	state.completedObjectives = {}
	state.shields = if pet then pet.shields else 0
	state.shieldIframeUntil = os.clock() + 1.0
	state.runStartTime = os.clock()

	applyPlayerStats(player)

	local ring1 = Config.RINGS[1]
	notifyEvent:FireClient(player, {
		type = "ArenaStarted",
		ring = 1,
		ringName = ring1.name,
		needed = ring1.objectiveCount,
		ordered = ring1.ordered,
		shields = state.shields,
		hardMode = state.hardMode,
	})
end

function PlayerManager.onObjectiveTouched(player: Player, objPart: BasePart, ringNum: number, objIdx: number, ordered: boolean)
	local state = playerStates[player]
	if not state or not state.inArena or state.currentRing ~= ringNum then
		return
	end
	if state.completedObjectives[objIdx] then
		return
	end

	local doneBefore = countMap(state.completedObjectives)
	if ordered and objIdx ~= doneBefore + 1 then
		local now = os.clock()
		if now - state.warnCooldown > 1.2 then
			state.warnCooldown = now
			notifyEvent:FireClient(player, {
				type = "WrongOrder",
				expected = doneBefore + 1,
			})
		end
		return
	end

	state.completedObjectives[objIdx] = true
	local done = doneBefore + 1
	local ringSpec = Config.RINGS[ringNum]
	local needed = if ringSpec then ringSpec.objectiveCount else 3

	notifyEvent:FireClient(player, {
		type = "ObjectiveUpdated",
		ring = ringNum,
		objPart = objPart,
		done = done,
		needed = needed,
	})

	if done >= needed then
		notifyEvent:FireClient(player, {
			type = "GateUnlocked",
			ring = ringNum,
		})
	end
end

function PlayerManager.onRingGateTouched(player: Player, ringNum: number)
	local state = playerStates[player]
	if not state or not state.inArena or state.currentRing ~= ringNum then
		return
	end

	local ringSpec = Config.RINGS[ringNum]
	local needed = if ringSpec then ringSpec.objectiveCount else 3
	if countMap(state.completedObjectives) < needed then
		local now = os.clock()
		if now - state.warnCooldown > 1.2 then
			state.warnCooldown = now
			notifyEvent:FireClient(player, {
				type = "GateLocked",
				done = countMap(state.completedObjectives),
				needed = needed,
			})
		end
		return
	end

	local _, winsVal, bestRingVal = getLeaderstats(player)
	if bestRingVal then
		bestRingVal.Value = math.max(bestRingVal.Value, ringNum)
	end

	if ringNum < Config.TOTAL_RINGS then
		local nextRing = Config.RINGS[ringNum + 1]
		state.currentRing = ringNum + 1
		state.completedObjectives = {}
		state.shieldIframeUntil = os.clock() + 1.0

		local character = player.Character
		if character then
			local spawnPos = Config.WORLD.ARENA_CENTER + Vector3.new(0, 4, nextRing.radius)
			teleportCharacter(character, spawnPos, spawnPos + Vector3.new(10, 0, 0))
		end

		notifyEvent:FireClient(player, {
			type = "RingCleared",
			clearedRing = ringNum,
			nextRing = nextRing.index,
			nextName = nextRing.name,
			needed = nextRing.objectiveCount,
			ordered = nextRing.ordered,
		})
	else
		-- 7바퀴 완주! 마지막 링 와장창 + 중앙 황금 알 부화!
		if winsVal then
			winsVal.Value += 1
		end
		if bestRingVal then
			bestRingVal.Value = Config.TOTAL_RINGS
		end

		state.inArena = false
		state.currentRing = 0
		state.completedObjectives = {}
		state.shields = 0

		local clearTime = os.clock() - state.runStartTime
		local eggType = if state.hardMode then "신화 알" else "황금 알"
		local rolledPet = rollEggPet(state.hardMode)

		if not hasPet(state, rolledPet.id) then
			table.insert(state.pets, rolledPet.id)
		end

		local currentPet = if state.equippedPetId then Config.PETS[state.equippedPetId] else nil
		if not currentPet or rolledPet.rank > currentPet.rank then
			state.equippedPetId = rolledPet.id
		end

		applyPlayerStats(player)

		local character = player.Character
		if character then
			local altarPos = Config.WORLD.ARENA_CENTER + Vector3.new(0, 4, 9)
			teleportCharacter(character, altarPos, Config.WORLD.ARENA_CENTER + Vector3.new(0, 4, 0))
		end

		-- 중앙 알 폭죽 연출
		for _, eggStatue in CollectionService:GetTagged(Config.TAGS.EGG_STATUE) do
			for _, descendant in eggStatue:GetDescendants() do
				if descendant:IsA("ParticleEmitter") then
					descendant:Emit(50)
				end
			end
		end

		notifyEvent:FireClient(player, {
			type = "RingCleared",
			clearedRing = Config.TOTAL_RINGS,
			nextRing = 0,
		})
		notifyEvent:FireClient(player, {
			type = "EggHatched",
			petId = rolledPet.id,
			eggType = eggType,
			clearTime = clearTime,
			pets = state.pets,
			equippedPetId = state.equippedPetId,
		})
	end
end

function PlayerManager.onHazardHit(player: Player)
	local state = playerStates[player]
	if not state or not state.inArena then
		return
	end

	local now = os.clock()
	if now < state.shieldIframeUntil then
		return
	end

	if state.shields > 0 then
		state.shields -= 1
		state.shieldIframeUntil = now + Config.PLAYER.SHIELD_IFRAME
		player:SetAttribute("Shields", state.shields)
		notifyEvent:FireClient(player, {
			type = "ShieldBlocked",
			remaining = state.shields,
		})
	else
		PlayerManager.returnToLobby(player, "hazard")
	end
end

local function handleRequestAction(player: Player, action: any, arg: any)
	if typeof(action) ~= "string" then
		return
	end
	local state = playerStates[player]
	if not state then
		return
	end

	if action == "ReturnLobby" then
		PlayerManager.returnToLobby(player, "manual")
	elseif action == "ToggleHardMode" then
		if state.inArena then
			return
		end
		state.hardMode = not state.hardMode
		player:SetAttribute("HardMode", state.hardMode)
		notifyEvent:FireClient(player, {
			type = "HardModeChanged",
			hardMode = state.hardMode,
		})
	elseif action == "EquipPet" then
		if typeof(arg) == "string" and hasPet(state, arg) and Config.PETS[arg] then
			state.equippedPetId = arg
			applyPlayerStats(player)
			notifyEvent:FireClient(player, {
				type = "InventoryUpdated",
				pets = state.pets,
				equippedPetId = state.equippedPetId,
			})
		end
	end
end

function PlayerManager.init()
	if initialized then
		return
	end
	initialized = true

	Players.RespawnTime = Config.PLAYER.RESPAWN_TIME
	notifyEvent, requestEvent = getOrCreateRemotes()

	requestEvent.OnServerEvent:Connect(handleRequestAction)

	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		playerStates[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end

	local fallTimer = 0
	local trainTimer = 0
	RunService.Heartbeat:Connect(function(dt: number)
		fallTimer += dt
		trainTimer += dt

		-- 1) 낙하 감지 -> 로비 복귀
		if fallTimer >= 0.15 then
			fallTimer = 0
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and hrp.Position.Y < Config.WORLD.FALL_RESPAWN_Y then
					local state = playerStates[player]
					if state and state.inArena then
						PlayerManager.returnToLobby(player, "fall")
					else
						teleportCharacter(character :: Model, Config.WORLD.LOBBY_SPAWN, Vector3.new(0, 4, -24))
					end
				end
			end
		end

		-- 2) 로비 런닝머신 훈련 감지 (0.5초 간격)
		if trainTimer >= 0.5 then
			trainTimer = 0
			local belts = CollectionService:GetTagged(Config.TAGS.TREADMILL_BELT)

			for _, player in Players:GetPlayers() do
				local state = playerStates[player]
				if not state or state.inArena then
					continue
				end
				local character = player.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local powerVal = getLeaderstats(player)
				if not hrp or not powerVal then
					continue
				end

				for _, belt in ipairs(belts) do
					if not belt:IsA("BasePart") then
						continue
					end
					local dx = math.abs(hrp.Position.X - belt.Position.X)
					local dz = math.abs(hrp.Position.Z - belt.Position.Z)
					local dy = hrp.Position.Y - belt.Position.Y
					if dx <= belt.Size.X * 0.5 + 0.8 and dz <= belt.Size.Z * 0.5 + 0.8 and dy >= 0 and dy <= 6.5 then
						local rawReq = belt:GetAttribute("RequiredPower")
						local req = if typeof(rawReq) == "number" then rawReq else 0
						if powerVal.Value < req then
							local now = os.clock()
							if now - state.warnCooldown > 2.0 then
								state.warnCooldown = now
								notifyEvent:FireClient(player, {
									type = "TreadmillLocked",
									required = req,
								})
							end
						else
							local rawRate = belt:GetAttribute("PowerPerSec")
							local rate = if typeof(rawRate) == "number" then rawRate else 2
							local pet = if state.equippedPetId then Config.PETS[state.equippedPetId] else nil
							local mult = if pet then pet.trainMultiplier else 1.0
							local gain = math.max(1, math.floor(rate * 0.5 * mult + 0.5))
							powerVal.Value += gain
							applyPlayerStats(player)
							notifyEvent:FireClient(player, {
								type = "TrainingTick",
								gain = gain,
								totalPower = powerVal.Value,
							})
						end
						break
					end
				end
			end
		end
	end)
end

return PlayerManager
