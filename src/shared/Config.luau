--!strict
-- 🌀 7링 스파이럴 런 설정 파일 (아빠와 아들이 숫자만 바꿔가며 밸런스를 조절할 수 있어요!)

local Config = {}

Config.GAME_TITLE = "🌀 7링 스파이럴 런"
Config.TOTAL_RINGS = 7

-- true이면 Play 시작 시 원형 7링 경기장을 자동으로 만들어 줘요.
Config.AUTO_BUILD_ARENA = true

-- true이면 스튜디오 기본 Baseplate를 Play 시에만 숨겨 떨어졌을 때 로비로 복귀시켜요.
Config.HIDE_DEFAULT_BASEPLATE = true

-- 월드 좌표
Config.WORLD = {
	ARENA_CENTER = Vector3.new(0, 0, -135), -- 원형 경기장 한가운데 좌표
	LOBBY_SPAWN = Vector3.new(0, 4, 14), -- 로비 복귀/시작 위치
	FALL_RESPAWN_Y = -22, -- 이 높이보다 아래로 떨어지면 로비로 복귀!
}

-- 플레이어 기본 능력치
Config.PLAYER = {
	BASE_WALK_SPEED = 18, -- 훈련/펫 없을 때 기본 속도
	BASE_JUMP_POWER = 52, -- 훈련/펫 없을 때 기본 점프력
	RESPAWN_TIME = 1.0, -- 리스폰 시간(초)
	SHIELD_IFRAME = 1.6, -- 펫 실드가 막아준 뒤 잠깐 무적 시간(초)
}

-- 런닝머신 훈련 보너스 계산 (속도는 과하게 안 올려주고, 발판 유지시간·점프로 부드럽게 쉬워져요!)
export type TrainingBonus = {
	level: number,
	speedBonus: number,
	jumpBonus: number,
	fadeBonus: number,
}

function Config.getTrainingBonuses(power: number): TrainingBonus
	local level = math.min(10, math.floor(math.sqrt(math.max(0, power) / 10)))
	return {
		level = level,
		speedBonus = level * 0.6, -- 최대 +6
		jumpBonus = level * 0.9, -- 최대 +9
		fadeBonus = level * 0.045, -- 사라지는 발판 최대 +0.45초 여유!
	}
end

-- 로비 런닝머신 4단계 (속도가 빠를수록 파워가 훨씬 빨리 올라요!)
export type TreadmillSpec = {
	id: string,
	name: string,
	speedDisplay: number,
	requiredPower: number,
	powerPerSec: number,
	color: Color3,
	posX: number,
}

Config.TREADMILLS = {
	{
		id = "Slow",
		name = "🐢 1단계 느림",
		speedDisplay = 16,
		requiredPower = 0,
		powerPerSec = 2,
		color = Color3.fromRGB(80, 215, 115),
		posX = -15,
	},
	{
		id = "Medium",
		name = "🏃 2단계 보통",
		speedDisplay = 24,
		requiredPower = 0,
		powerPerSec = 5,
		color = Color3.fromRGB(65, 175, 255),
		posX = -5,
	},
	{
		id = "Fast",
		name = "⚡ 3단계 빠름",
		speedDisplay = 34,
		requiredPower = 60,
		powerPerSec = 12,
		color = Color3.fromRGB(175, 105, 255),
		posX = 5,
	},
	{
		id = "Turbo",
		name = "🔥 4단계 터보",
		speedDisplay = 46,
		requiredPower = 180,
		powerPerSec = 25,
		color = Color3.fromRGB(255, 145, 50),
		posX = 15,
	},
} :: { TreadmillSpec }

-- 7개 동심원 레인 설정 (안쪽으로 갈수록 반지름·폭이 좁아지고 기믹이 어려워져요!)
export type RingSpec = {
	index: number,
	name: string,
	radius: number,
	width: number,
	segments: number,
	color: Color3,
	objectiveLabel: string,
	objectiveCount: number,
	ordered: boolean,
}

Config.RINGS = {
	{
		index = 1,
		name = "초록 워밍업 링",
		radius = 104,
		width = 13.0,
		segments = 36,
		color = Color3.fromRGB(85, 210, 115),
		objectiveLabel = "스위치",
		objectiveCount = 3,
		ordered = false,
	},
	{
		index = 2,
		name = "점프 갭 링",
		radius = 87,
		width = 11.5,
		segments = 32,
		color = Color3.fromRGB(255, 210, 70),
		objectiveLabel = "에너지",
		objectiveCount = 3,
		ordered = false,
	},
	{
		index = 3,
		name = "유리 붕괴 링",
		radius = 72,
		width = 10.0,
		segments = 28,
		color = Color3.fromRGB(175, 120, 255),
		objectiveLabel = "열쇠",
		objectiveCount = 3,
		ordered = false,
	},
	{
		index = 4,
		name = "회전 레이저 링",
		radius = 58.5,
		width = 8.5,
		segments = 24,
		color = Color3.fromRGB(255, 115, 75),
		objectiveLabel = "배터리",
		objectiveCount = 3,
		ordered = false,
	},
	{
		index = 5,
		name = "움직이는 파도 링",
		radius = 46.5,
		width = 7.0,
		segments = 22,
		color = Color3.fromRGB(70, 195, 255),
		objectiveLabel = "코어",
		objectiveCount = 3,
		ordered = false,
	},
	{
		index = 6,
		name = "순서 콤보 링",
		radius = 36,
		width = 5.5,
		segments = 20,
		color = Color3.fromRGB(255, 95, 165),
		objectiveLabel = "순서 스위치",
		objectiveCount = 3,
		ordered = true, -- ① -> ② -> ③ 순서대로!
	},
	{
		index = 7,
		name = "파이널 외줄 링",
		radius = 27,
		width = 4.2,
		segments = 18,
		color = Color3.fromRGB(255, 70, 70),
		objectiveLabel = "왕관 열쇠",
		objectiveCount = 3,
		ordered = true, -- ① -> ② -> ③ 순서대로!
	},
} :: { RingSpec }

-- 사라지는 발판 설정
Config.DISAPPEAR = {
	BASE_FADE_TIME = 0.75, -- 기본 사라지는 시간(초)
	HARD_MODE_PENALTY = 0.22, -- 하드 모드일 때 더 빨리 사라짐(초)
	MIN_FADE_TIME = 0.35, -- 최소 보장 시간
	RESPAWN_TIME = 2.4, -- 다시 나타나는 시간(초)
}

-- 펫 도감 (좋은 펫일수록 실드 🛡️, 속도, 점프, 발판 여유시간, 훈련 배수가 올라가요!)
export type PetSpec = {
	id: string,
	name: string,
	rarity: string,
	rarityColor: Color3,
	bodyColor: Color3,
	accentColor: Color3,
	style: string,
	rank: number,
	speedBonus: number,
	jumpBonus: number,
	fadeBonus: number,
	shields: number,
	trainMultiplier: number,
}

Config.PET_ORDER = { "Slime", "Chick", "Puppy", "Dino", "Dragon", "Phoenix" }

Config.PETS = {
	Slime = {
		id = "Slime",
		name = "젤리 슬라임",
		rarity = "일반",
		rarityColor = Color3.fromRGB(165, 225, 175),
		bodyColor = Color3.fromRGB(95, 235, 150),
		accentColor = Color3.fromRGB(205, 255, 225),
		style = "Slime",
		rank = 1,
		speedBonus = 1.0,
		jumpBonus = 1.5,
		fadeBonus = 0.08,
		shields = 0,
		trainMultiplier = 1.15,
	},
	Chick = {
		id = "Chick",
		name = "노랑 병아리",
		rarity = "일반",
		rarityColor = Color3.fromRGB(255, 235, 130),
		bodyColor = Color3.fromRGB(255, 225, 70),
		accentColor = Color3.fromRGB(255, 145, 45),
		style = "Chick",
		rank = 2,
		speedBonus = 1.5,
		jumpBonus = 2.5,
		fadeBonus = 0.12,
		shields = 0,
		trainMultiplier = 1.25,
	},
	Puppy = {
		id = "Puppy",
		name = "구름 강아지",
		rarity = "레어",
		rarityColor = Color3.fromRGB(100, 195, 255),
		bodyColor = Color3.fromRGB(235, 242, 255),
		accentColor = Color3.fromRGB(120, 175, 255),
		style = "Puppy",
		rank = 3,
		speedBonus = 2.2,
		jumpBonus = 3.5,
		fadeBonus = 0.18,
		shields = 1, -- 장애물 1회 방어!
		trainMultiplier = 1.5,
	},
	Dino = {
		id = "Dino",
		name = "초록 티라노",
		rarity = "에픽",
		rarityColor = Color3.fromRGB(195, 120, 255),
		bodyColor = Color3.fromRGB(70, 200, 115),
		accentColor = Color3.fromRGB(255, 205, 65),
		style = "Dino",
		rank = 4,
		speedBonus = 3.0,
		jumpBonus = 4.5,
		fadeBonus = 0.25,
		shields = 1,
		trainMultiplier = 1.85,
	},
	Dragon = {
		id = "Dragon",
		name = "별빛 드래곤",
		rarity = "전설",
		rarityColor = Color3.fromRGB(255, 185, 60),
		bodyColor = Color3.fromRGB(85, 110, 255),
		accentColor = Color3.fromRGB(255, 215, 70),
		style = "Dragon",
		rank = 5,
		speedBonus = 4.0,
		jumpBonus = 6.0,
		fadeBonus = 0.35,
		shields = 2, -- 장애물 2회 방어!
		trainMultiplier = 2.4,
	},
	Phoenix = {
		id = "Phoenix",
		name = "황금 불사조",
		rarity = "신화",
		rarityColor = Color3.fromRGB(255, 95, 145),
		bodyColor = Color3.fromRGB(255, 110, 50),
		accentColor = Color3.fromRGB(255, 235, 95),
		style = "Phoenix",
		rank = 6,
		speedBonus = 5.0,
		jumpBonus = 7.5,
		fadeBonus = 0.45,
		shields = 3, -- 장애물 3회 방어!
		trainMultiplier = 3.0,
	},
} :: { [string]: PetSpec }

-- 알 부화 확률 테이블
Config.EGG_POOLS = {
	NORMAL = {
		{ id = "Slime", weight = 25 },
		{ id = "Chick", weight = 20 },
		{ id = "Puppy", weight = 28 },
		{ id = "Dino", weight = 17 },
		{ id = "Dragon", weight = 8 },
		{ id = "Phoenix", weight = 2 },
	},
	HARD = {
		{ id = "Puppy", weight = 18 },
		{ id = "Dino", weight = 36 },
		{ id = "Dragon", weight = 32 },
		{ id = "Phoenix", weight = 14 },
	},
}

-- CollectionService 태그
Config.TAGS = {
	START_TRIGGER = "StartTrigger",
	OBJECTIVE = "RingObjective",
	RING_GATE = "RingGate",
	KILL = "KillPart",
	DISAPPEAR = "DisappearingPlatform",
	MOVING = "MovingPlatform",
	SPINNER = "SpinningHazard",
	TREADMILL_BELT = "TreadmillBelt",
	EGG_STATUE = "EggStatue",
}

-- 서버-클라이언트 통신용 RemoteEvent
Config.REMOTES = {
	FOLDER = "SpiralArenaEvents",
	NOTIFY_CLIENT = "NotifyClient",
	REQUEST_ACTION = "RequestAction",
}

-- 선택 효과음 ID (비워 두면 오류 없이 조용히 실행)
Config.SOUNDS = {
	OBJECTIVE = "",
	RING_COLLAPSE = "",
	SHIELD = "",
	EGG_HATCH = "",
}

return Config
