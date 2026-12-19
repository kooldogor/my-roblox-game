--!strict
-- 서버 시작 진입점: 플레이어 관리 -> 7링 원형 경기장 생성 -> 기믹 활성화

local PlayerManager = require(script:WaitForChild("PlayerManager"))
local ArenaBuilder = require(script:WaitForChild("ArenaBuilder"))
local GimmickManager = require(script:WaitForChild("GimmickManager"))

PlayerManager.init()
ArenaBuilder.build()
GimmickManager.start(PlayerManager)

print("🌀 [SpiralArena] 7링 스파이럴 런 서버 준비 완료!")
