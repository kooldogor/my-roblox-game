--!strict
-- 클라이언트 시작 진입점: 서버 이벤트 연결 -> 이펙트 / 3D 펫 / HUD 실행

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local eventsFolder = ReplicatedStorage:WaitForChild(Config.REMOTES.FOLDER)
local notifyEvent = eventsFolder:WaitForChild(Config.REMOTES.NOTIFY_CLIENT) :: RemoteEvent
local requestEvent = eventsFolder:WaitForChild(Config.REMOTES.REQUEST_ACTION) :: RemoteEvent

local EffectsController = require(script:WaitForChild("EffectsController"))
local PetController = require(script:WaitForChild("PetController"))
local HudController = require(script:WaitForChild("HudController"))

EffectsController.start(notifyEvent)
PetController.start()
HudController.start(notifyEvent, requestEvent)

print("🌀 [SpiralArena] 클라이언트 준비 완료!")
