--!strict
-- Fighter: trạng thái chiến đấu của một người chơi (máu, mana, hồi chiêu, ngất, miễn thương, trói). Thuần logic, giờ do nơi gọi đưa vào.
local Fighter = {}

export type Rules = {
	ManaRegen: number,
	HpRegenOutOfCombat: number,
	HpRegenIdleAfter: number,
	DownSeconds: number,
	Dash: { distance: number, seconds: number, immune: number, cooldown: number },
}
export type Slot = "skill1" | "skill2" | "fusion" | "dash"
export type Fighter = {
	hp: number,
	hpMax: number,
	mana: number,
	manaMax: number,
	downUntil: number?,
	immuneUntil: number,
	stunUntil: number,
	readyAt: { [Slot]: number },
	lastCombatAt: number, -- ra đòn hoặc bị trúng
	lastAttackAt: number, -- chỉ tính lúc mình ra đòn
	graceUntil: number, -- miễn thương sau khi tỉnh lại, dịch chuyển; mất khi ra đòn
	downSeconds: number?, -- ghi đè thời gian ngất (trong sân boss)
}
export type Denied = "Down" | "Cooldown" | "Mana" | "Locked"

function Fighter.new(hpMax: number, manaMax: number, now: number): Fighter
	return {
		hp = hpMax,
		hpMax = hpMax,
		mana = manaMax,
		manaMax = manaMax,
		immuneUntil = 0,
		stunUntil = 0,
		readyAt = { skill1 = 0, skill2 = 0, fusion = 0, dash = 0 },
		lastCombatAt = now - 100,
		lastAttackAt = now - 100,
		graceUntil = 0,
	}
end

function Fighter.isDown(f: Fighter, now: number): boolean
	return f.downUntil ~= nil and now < f.downUntil
end

-- Đổi giới hạn (lên cấp, cộng điểm): giữ nguyên tỉ lệ máu và mana đang có
function Fighter.setMax(f: Fighter, hpMax: number, manaMax: number)
	f.hp = math.min(hpMax, f.hp / f.hpMax * hpMax)
	f.mana = math.min(manaMax, f.mana / f.manaMax * manaMax)
	f.hpMax, f.manaMax = hpMax, manaMax
end

-- Hồi mana đều; máu hồi nhanh khi 5 giây không đánh nhau. Đang ngất thì không hồi.
function Fighter.regen(f: Fighter, dt: number, now: number, rules: Rules)
	if Fighter.isDown(f, now) then
		return
	end
	f.mana = math.min(f.manaMax, f.mana + rules.ManaRegen * dt)
	if now - f.lastCombatAt >= rules.HpRegenIdleAfter then
		f.hp = math.min(f.hpMax, f.hp + f.hpMax * rules.HpRegenOutOfCombat * dt)
	end
end

-- Nhận sát thương. Trả về số máu thật bị trừ và có vừa ngất hay không. Miễn thương, đang ngất thì không nhận.
function Fighter.damage(f: Fighter, amount: number, now: number, rules: Rules): (number, boolean)
	if amount ~= amount or amount <= 0 or Fighter.isDown(f, now) or now < f.immuneUntil or now < f.graceUntil then
		return 0, false
	end
	local dealt = math.min(f.hp, amount)
	f.hp -= dealt
	f.lastCombatAt = now
	if f.hp <= 0 then
		f.downUntil = now + (f.downSeconds or rules.DownSeconds)
		return dealt, true
	end
	return dealt, false
end

function Fighter.attacked(f: Fighter, now: number)
	f.lastCombatAt, f.lastAttackAt, f.graceUntil = now, now, 0
end

function Fighter.heal(f: Fighter, amount: number, now: number)
	if amount > 0 and not Fighter.isDown(f, now) then
		f.hp = math.min(f.hpMax, f.hp + amount)
	end
end

-- Tỉnh lại: đầy máu, nửa mana, miễn thương ngắn để không bị đánh ngay
function Fighter.revive(f: Fighter, now: number, grace: number?)
	f.downUntil = nil
	f.hp = f.hpMax
	f.mana = math.max(f.mana, f.manaMax * 0.5)
	f.graceUntil = now + (grace or 0)
	f.lastCombatAt, f.lastAttackAt = now - 100, now - 100
end

-- Trói (Rễ Trói): không đi, không tung chiêu cho tới hết giờ
function Fighter.stun(f: Fighter, seconds: number, now: number)
	if now >= f.immuneUntil then
		f.stunUntil = math.max(f.stunUntil, now + seconds)
	end
end

function Fighter.setImmune(f: Fighter, seconds: number, now: number)
	f.immuneUntil = math.max(f.immuneUntil, now + seconds)
end

-- Kiểm tra có tung được chiêu không. Trả về nil nếu được, hoặc lý do bị từ chối.
function Fighter.denied(f: Fighter, slot: Slot, cost: number, now: number): Denied?
	if Fighter.isDown(f, now) or now < f.stunUntil then
		return "Down"
	elseif now < f.readyAt[slot] then
		return "Cooldown"
	elseif f.mana < cost then
		return "Mana"
	end
	return nil
end

function Fighter.spend(f: Fighter, slot: Slot, cost: number, cooldown: number, now: number)
	f.mana -= cost
	f.readyAt[slot] = now + cooldown
	Fighter.attacked(f, now)
end

-- Lướt: miễn thương trong rules.Dash.immune giây. Trả về false nếu đang hồi, ngất hoặc bị trói.
function Fighter.dash(f: Fighter, now: number, rules: Rules): boolean
	if Fighter.denied(f, "dash", 0, now) then
		return false
	end
	f.readyAt.dash = now + rules.Dash.cooldown
	f.immuneUntil = math.max(f.immuneUntil, now + rules.Dash.immune)
	return true
end

return Fighter
