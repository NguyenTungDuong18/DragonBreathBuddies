--!strict
-- Fallback: tiếng tạm khi AudioIds còn trống, chỉ dùng file nằm sẵn trong mọi máy cài Roblox (rbxasset://sounds/...).
-- Chưa nghe thử được ngoài Studio. File nào không có trên máy thì SoundPool tự bỏ qua, không thử lại.
--
-- Độ chắc chắn từng file còn tồn tại:
--   Cao (script nhân vật mặc định của Roblox đang dùng): action_jump.mp3, action_jump_land.mp3, action_falling.ogg,
--       action_footsteps_plastic.mp3, action_get_up.mp3, action_swim.mp3, impact_water.mp3
--   Cao (tài liệu và mẫu cũ dùng nhiều năm): electronicpingshort.wav, bass.wav, clickfast.wav, snap.mp3, swordslash.wav, swordlunge.wav, unsheath.wav
--   Vừa: hit.wav, splat.wav, flashbulb.wav, victory.wav, SWITCH3.wav, impact_explosion_03.mp3
export type Ref = { file: string, speed: number, volume: number, loop: boolean? }

local Fallback = {}

local PING, WIND, STEP, LAND = "electronicpingshort.wav", "action_falling.ogg", "action_footsteps_plastic.mp3", "action_jump_land.mp3"
local BOOM = "impact_explosion_03.mp3"

local refs: { [string]: Ref } = {}
Fallback.refs = refs

local function use(name: string, file: string, speed: number, volume: number)
	refs[name] = { file = "rbxasset://sounds/" .. file, speed = speed, volume = volume }
end

-- Hơi thở: tiếng gió có sẵn, mỗi hệ một cao độ. Đầu và cuối hơi bằng tiếng kiếm vút, chỉnh chậm lại.
use("BreathStartFire", "swordlunge.wav", 0.55, 0.8)
use("BreathLoopFire", WIND, 0.7, 1)
use("BreathStartWind", "swordlunge.wav", 0.9, 0.7)
use("BreathLoopWind", WIND, 1.25, 0.9)
use("BreathStartIce", PING, 2.2, 0.35)
use("BreathLoopIce", WIND, 1.7, 0.6)
use("BreathStartStorm", "flashbulb.wav", 0.8, 0.5)
use("BreathLoopStorm", WIND, 0.95, 0.8)
use("CrystalHit", PING, 2.6, 0.22)
use("CrystalCrack", "snap.mp3", 1.2, 0.6)
use("CrystalBreak", "snap.mp3", 0.75, 0.9)
use("Gold", PING, 2, 0.3)
use("Heart", PING, 1.5, 0.35)
-- Trứng và rồng con
use("EggShake", STEP, 0.8, 0.5)
use("EggCrack", "snap.mp3", 1, 0.7)
use("EggHold", WIND, 2.2, 0.15)
use("EggBurst", "snap.mp3", 0.6, 1)
use("BabyPeek", "action_jump.mp3", 2.2, 0.3)
use("BabyShake", PING, 3, 0.3)
use("BabyChirp", "action_jump.mp3", 1.9, 0.35)
use("YouthCall", "action_jump.mp3", 1.1, 0.45)
use("AdultRoar", BOOM, 0.42, 0.7)
use("AdultGrowl", BOOM, 0.3, 0.45)
use("AdultBreathe", WIND, 0.5, 0.35)
use("HatchReveal_Common", PING, 1.5, 0.4)
use("HatchReveal_Rare", "victory.wav", 1.2, 0.35)
use("HatchReveal_Epic", "victory.wav", 1, 0.4)
use("HatchReveal_Legendary", "victory.wav", 0.9, 0.5)
use("HatchReveal_Mythic", "victory.wav", 0.8, 0.55)
-- Cưỡi rồng, bước chân
use("MountRunStep", STEP, 0.9, 0.6)
use("MountLeap", "action_jump.mp3", 1, 0.5)
use("MountFlip", "swordslash.wav", 0.8, 0.45)
use("MountLand", LAND, 0.6, 0.8)
use("DismountLand", LAND, 1.1, 0.5)
use("AdultLand", BOOM, 0.6, 0.6)
use("FootHeavy", LAND, 0.55, 0.9)
use("FootYouth", STEP, 0.7, 0.6)
use("FootBaby", STEP, 1.5, 0.35)
-- Tiếng nền
use("FlightWindLo", WIND, 0.8, 0.5)
use("FlightWindHi", WIND, 1.2, 0.9)
use("LanternBell", PING, 1.33, 0.18)
use("CaveDrip", PING, 3, 0.14)
use("CaveAir", WIND, 0.3, 0.3)
use("BirdCall", PING, 4, 0.08)
use("SeaLoop", "action_swim.mp3", 0.4, 0.22)
use("TornadoBurst", BOOM, 0.75, 0.6)
use("TornadoLoop", WIND, 0.55, 1)
use("StingAscend", "victory.wav", 0.7, 0.5)
use("StingFusion", "unsheath.wav", 0.7, 0.6)
use("StingLevelUp", "victory.wav", 1.1, 0.4)
use("UiClick", "clickfast.wav", 1, 0.6)
use("UiOpen", "SWITCH3.wav", 1.2, 0.5)
use("UiClose", "SWITCH3.wav", 0.9, 0.5)
use("UiError", "bass.wav", 0.8, 0.4)
use("UiBuy", PING, 1.7, 0.45)

-- ===== Nhạc tự sinh rất thưa bằng một tiếng "ping" chỉnh cao độ =====
-- Mọi nốt dùng CÙNG một file nên luôn hợp nhau dù không biết file đó là nốt gì. Không ghép bass.wav vì có thể lệch tông.
-- Bản này chỉ để game khỏi im lặng, không thay được nhạc thật.
Fallback.PING = "rbxasset://sounds/" .. PING
local BAC, NAM = { 0, 2, 5, 7, 9, 12, 14, 17 }, { 0, 3, 5, 7, 10, 12, 15, 17 }
export type Tune = { beat: number, scale: { number }, melody: { number }, low: { number }, base: number, volume: number }
-- melody: bậc trong thang âm (0 = nghỉ), mỗi ô nửa phách; low: nốt trầm mỗi 8 ô
local tunes: { [string]: Tune } = {
	Bay = { beat = 0.32, scale = BAC, base = 0.75, volume = 0.16, low = { 1, 4, 3, 4 },
		melody = { 4, 0, 0, 5, 6, 0, 5, 0, 4, 0, 3, 0, 0, 0, 0, 0, 5, 0, 0, 6, 7, 0, 6, 5, 4, 0, 0, 0, 0, 0, 0, 0 } },
	Plaza = { beat = 0.3, scale = BAC, base = 0.84, volume = 0.16, low = { 1, 3, 4, 1 },
		melody = { 1, 0, 3, 0, 4, 0, 5, 4, 0, 0, 3, 0, 4, 0, 0, 0, 6, 0, 5, 0, 4, 0, 3, 2, 0, 0, 3, 0, 1, 0, 0, 0 } },
	Cave = { beat = 0.55, scale = NAM, base = 0.5, volume = 0.13, low = { 1, 1, 4, 3 },
		melody = { 5, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } },
}
Fallback.tunes = tunes

function Fallback.pitch(tune: Tune, degree: number): number
	return tune.base * 2 ^ (tune.scale[degree] / 12)
end

return Fallback
