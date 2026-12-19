--!strict
-- 장착한 펫(EquippedPet 속성)을 모든 플레이어 옆에 귀여운 3D 모델로 띄워 따라다니게 하는 모듈

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local PetController = {}

type PetEntry = {
	model: Model,
	currentCFrame: CFrame,
	petId: string,
}

local function makePetPart(parent: Instance, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("LocalOffset", offset)
	p.Parent = parent
	return p
end

local function buildPetModel(petSpec: Config.PetSpec): Model
	local model = Instance.new("Model")
	model.Name = "Pet_" .. petSpec.id

	local bodyShape = if petSpec.style == "Slime" or petSpec.style == "Chick"
		then Enum.PartType.Ball
		else Enum.PartType.Block
	local bodyMat = if petSpec.style == "Phoenix" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local bodyTrans = if petSpec.style == "Slime" then 0.15 else 0

	local body = makePetPart(model, "Body", Vector3.new(1.8, 1.6, 1.8), CFrame.new(0, 0, 0), petSpec.bodyColor, bodyMat, bodyShape, bodyTrans)
	model.PrimaryPart = body

	-- 귀여운 눈 2개 (앞쪽은 -Z)
	makePetPart(model, "EyeL", Vector3.new(0.28, 0.34, 0.18), CFrame.new(-0.38, 0.22, -0.86), Color3.fromRGB(25, 25, 32))
	makePetPart(model, "EyeR", Vector3.new(0.28, 0.34, 0.18), CFrame.new(0.38, 0.22, -0.86), Color3.fromRGB(25, 25, 32))
	makePetPart(model, "EyeShineL", Vector3.new(0.1, 0.1, 0.08), CFrame.new(-0.33, 0.3, -0.94), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
	makePetPart(model, "EyeShineR", Vector3.new(0.1, 0.1, 0.08), CFrame.new(0.43, 0.3, -0.94), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)

	if petSpec.style == "Chick" then
		-- 병아리 부리 & 벼슬
		makePetPart(model, "Beak", Vector3.new(0.42, 0.24, 0.45), CFrame.new(0, -0.05, -0.98), petSpec.accentColor)
		makePetPart(model, "Crest", Vector3.new(0.28, 0.42, 0.35), CFrame.new(0, 0.92, 0), petSpec.accentColor)
	elseif petSpec.style == "Puppy" then
		-- 강아지 귀 & 꼬리
		makePetPart(model, "EarL", Vector3.new(0.42, 0.85, 0.42), CFrame.new(-0.82, 0.55, 0) * CFrame.Angles(0, 0, math.rad(18)), petSpec.accentColor)
		makePetPart(model, "EarR", Vector3.new(0.42, 0.85, 0.42), CFrame.new(0.82, 0.55, 0) * CFrame.Angles(0, 0, math.rad(-18)), petSpec.accentColor)
		makePetPart(model, "Tail", Vector3.new(0.32, 0.32, 0.72), CFrame.new(0, 0.1, 1.05) * CFrame.Angles(math.rad(25), 0, 0), petSpec.accentColor)
	elseif petSpec.style == "Dino" then
		-- 티라노 등 뿔 3개
		makePetPart(model, "Spike1", Vector3.new(0.36, 0.48, 0.42), CFrame.new(0, 0.92, -0.25), petSpec.accentColor)
		makePetPart(model, "Spike2", Vector3.new(0.32, 0.42, 0.38), CFrame.new(0, 0.82, 0.35), petSpec.accentColor)
		makePetPart(model, "Tail", Vector3.new(0.65, 0.55, 0.95), CFrame.new(0, -0.2, 1.15), petSpec.bodyColor)
	elseif petSpec.style == "Dragon" or petSpec.style == "Phoenix" then
		-- 드래곤 / 불사조 날개 & 왕관 뿔
		local wingMat = if petSpec.style == "Phoenix" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		makePetPart(model, "WingL", Vector3.new(1.35, 0.78, 0.22), CFrame.new(-1.45, 0.25, 0.2) * CFrame.Angles(0, math.rad(-20), math.rad(18)), petSpec.accentColor, wingMat)
		makePetPart(model, "WingR", Vector3.new(1.35, 0.78, 0.22), CFrame.new(1.45, 0.25, 0.2) * CFrame.Angles(0, math.rad(20), math.rad(-18)), petSpec.accentColor, wingMat)
		makePetPart(model, "HornL", Vector3.new(0.24, 0.62, 0.24), CFrame.new(-0.48, 0.98, 0) * CFrame.Angles(0, 0, math.rad(18)), petSpec.accentColor, Enum.Material.Neon)
		makePetPart(model, "HornR", Vector3.new(0.24, 0.62, 0.24), CFrame.new(0.48, 0.98, 0) * CFrame.Angles(0, 0, math.rad(-18)), petSpec.accentColor, Enum.Material.Neon)
	end

	-- 에픽 이상 반짝이 효과
	if petSpec.rank >= 4 then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(petSpec.rarityColor, Color3.fromRGB(255, 255, 255))
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Speed = NumberRange.new(0.8, 2.2)
		sparkles.Lifetime = NumberRange.new(0.4, 0.85)
		sparkles.Rate = if petSpec.rank >= 6 then 16 else 9
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = body
	end

	return model
end

local function positionPetModel(entry: PetEntry, cf: CFrame)
	for _, child in ipairs(entry.model:GetChildren()) do
		if child:IsA("BasePart") then
			local offset = child:GetAttribute("LocalOffset")
			if typeof(offset) == "CFrame" then
				child.CFrame = cf * offset
			end
		end
	end
end

function PetController.start()
	local petFolder = Workspace:FindFirstChild("ClientPets")
	if not petFolder then
		local f = Instance.new("Folder")
		f.Name = "ClientPets"
		f.Parent = Workspace
		petFolder = f
	end

	local activePets: { [Player]: PetEntry } = {}

	local function removePet(player: Player)
		local entry = activePets[player]
		if entry then
			entry.model:Destroy()
			activePets[player] = nil
		end
	end

	local function refreshPet(player: Player)
		local petId = player:GetAttribute("EquippedPet")
		if typeof(petId) ~= "string" or petId == "" or not Config.PETS[petId] then
			removePet(player)
			return
		end

		local existing = activePets[player]
		if existing and existing.petId == petId then
			return
		end

		removePet(player)
		local spec = Config.PETS[petId]
		local model = buildPetModel(spec)
		model.Parent = petFolder

		local startCF = CFrame.new(0, 6, 0)
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			startCF = hrp.CFrame * CFrame.new(2.8, 1.8, 1.5)
		end

		local entry: PetEntry = {
			model = model,
			currentCFrame = startCF,
			petId = petId,
		}
		positionPetModel(entry, startCF)
		activePets[player] = entry
	end

	local function watchPlayer(player: Player)
		player:GetAttributeChangedSignal("EquippedPet"):Connect(function()
			refreshPet(player)
		end)
		refreshPet(player)
	end

	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(removePet)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local alpha = math.clamp(dt * 8, 0, 1)
		for player, entry in activePets do
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local bob = math.sin(elapsed * 3.5 + (player.UserId % 7)) * 0.45
				local targetCF = hrp.CFrame * CFrame.new(2.8, 1.7 + bob, 1.4)
				entry.currentCFrame = entry.currentCFrame:Lerp(targetCF, alpha)
				positionPetModel(entry, entry.currentCFrame)
			end
		end
	end)
end

return PetController
