--!strict
-- AudioBridge: gọi AudioController của đội Âm thanh mà không sợ thiếu hay lỗi. Âm thanh hỏng thì game chỉ im lặng.
local OptionalModules = require(script.Parent.OptionalModules)

local AudioBridge = {}

local controller: any = nil
local wanted = { music = true, sound = true }

local function call(name: string, ...: any)
	if controller and type(controller[name]) == "function" then
		local ok, err = pcall(controller[name], ...)
		if not ok then
			warn(`[DBB] Âm thanh lỗi ở {name}: {err}`)
			if name == "step" then
				controller.step = nil -- lỗi mỗi khung hình thì tắt luôn, không spam Output
			end
		end
	end
end

-- Có yield
function AudioBridge.load(root: Instance)
	local module = OptionalModules.load(root:FindFirstChild("Audio"), "AudioController", "init")
	if module then
		controller = table.clone(module)
		call("init")
		call("setMusic", wanted.music)
		call("setSound", wanted.sound)
	end
end

function AudioBridge.step(dt: number)
	call("step", dt)
end

function AudioBridge.ui(name: "Hover" | "Click" | "Open" | "Close" | "Error" | "Buy" | "Points" | "Merge")
	call("ui", name)
end

-- Tiếng của khoảnh khắc, gọi đúng khung hình (ở đây chỉ chuyển tiếp, AudioController lo phát):
--   Cưỡi rồng: MountRunStep, MountLeap, MountFlip, MountLand, DismountLand
--   Trứng nở: EggShake, EggCrack1, EggCrack2, EggCrack3, EggHold, EggBurst, BabyPeek, BabyShake,
--             HatchReveal_Common, HatchReveal_Rare, HatchReveal_Epic, HatchReveal_Legendary, HatchReveal_Mythic
--   Chiến đấu (phát NGAY trên máy mình; Remote tới sau của cùng việc tự im để khỏi kêu đôi): HitBreath, HitSkill, HitStrong, MobPurify,
--             BreathOn, BreathOff (hơi của mình), PlayerHurt, PlayerDown, PlayerUp, BreathEmpty (cạn hơi), BreathReady (hồi xong), Deny (hết mana, hồi chiêu), CastFire1|2, CastWind1|2, CastIce1|2, CastStorm1|2, CastFusion,
--             XpTick (mỗi hạt kinh nghiệm vào thanh), LevelUp, EvolveStart, EvolveReveal,
--             PointsAdd, SealMerge (giao diện; hoặc AudioBridge.ui("Points") và ui("Merge"))
--   Tên cũ vẫn dùng được: YouthHop, YouthSit, AdultLeap, AdultLand, AdultRoar, Dismount
function AudioBridge.cue(kind: string, at: CFrame)
	call("cue", kind, at)
end

-- Bảng admin "Âm A/B": mỗi nhóm tiếng có bản mới (A) và bản cũ (B) để nghe rồi chọn. Danh sách rỗng khi âm thanh chưa nạp
function AudioBridge.abGroups(): { string }
	return if controller then controller.abGroups else {}
end

function AudioBridge.abGet(group: string): "A" | "B"
	return if controller then controller.abGet(group) else "A"
end

function AudioBridge.abSet(group: string, pick: "A" | "B")
	call("abSet", group, pick)
end

function AudioBridge.setMusic(on: boolean)
	wanted.music = on
	call("setMusic", on)
end

function AudioBridge.setSound(on: boolean)
	wanted.sound = on
	call("setSound", on)
end

return AudioBridge
