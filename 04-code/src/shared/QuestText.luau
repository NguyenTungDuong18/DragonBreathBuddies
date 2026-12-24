--!strict
-- QuestText: chữ của nhiệm vụ chính, người dẫn chuyện và điều kiện tiến hóa (vi, en). Khóa trùng id trong Balance/Quests.
-- GIAODIEN đọc ở QuestTracker, EvolvePanel; không cần chép sang Strings.
export type Entry = { title: string, line: string, hint: string } -- line: lời người dẫn chuyện; hint: việc cần làm, ngắn

local QuestText = {}

QuestText.narrators = {
	HonRongCo = { vi = "Hồn Rồng Cổ", en = "Ancient Dragon Spirit" },
	BaThen = { vi = "Bà Then bản tre", en = "Granny Then of the Bamboo Village" },
} :: { [string]: { vi: string, en: string } }

local entries: { [string]: { vi: Entry, en: Entry } } = {
	m01_hatch = {
		vi = { title = "Trứng đầu tiên", line = "Cháu nghe thấy không? Quả trứng đang gọi cháu đó. Về chuồng, đặt nó vào ổ nhé.", hint = "Ấp trứng ở chuồng" },
		en = { title = "The first egg", line = "Can you hear it? The egg is calling you. Go home and set it in the nest.", hint = "Hatch the egg at your nest" },
	},
	m02_purify = {
		vi = { title = "Thanh tẩy Măng Tinh", line = "Đám Măng Tinh là giấc mơ dữ của Rồng Mẹ tràn ra. Phun hơi thanh tẩy chúng, chúng sẽ hóa đom đóm.", hint = "Thanh tẩy 3 Măng Tinh" },
		en = { title = "Purify the Sprout Imps", line = "Sprout Imps are Mother Dragon's bad dreams spilling out. Breathe on them and they turn into fireflies.", hint = "Purify 3 Sprout Imps" },
	},
	m03_fusion = {
		vi = { title = "Mượn sức Rồng Cổ", line = "Ta cho cháu mượn một chút sức. Thử Hợp Hơi xem, đó là hơi thở hai rồng hòa làm một.", hint = "Dùng Hợp Hơi một lần" },
		en = { title = "Borrow my strength", line = "I will lend you a little power. Try a Fusion Breath: two dragons breathing as one.", hint = "Cast Fusion Breath once" },
	},
	m04_points = {
		vi = { title = "Điểm đầu tiên", line = "Cháu vừa lớn lên rồi. Hãy chọn con rồng của mình sẽ mạnh theo kiểu nào.", hint = "Cộng 3 điểm chỉ số" },
		en = { title = "Your first points", line = "You have grown. Choose what kind of dragon yours will become.", hint = "Spend 3 stat points" },
	},
	m05_tour = {
		vi = { title = "Một vòng trên mây", line = "Lên lưng ta, cháu sẽ thấy cả vùng đất này. Thổi còi gọi ta nào.", hint = "Dùng Còi Rồng Cổ" },
		en = { title = "A ride above the clouds", line = "Climb on my back and see the whole land. Blow the whistle to call me.", hint = "Use the Ancient Dragon Whistle" },
	},
	m06_level5 = {
		vi = { title = "Lớn thêm chút nữa", line = "Bìa Rừng còn nhiều Măng Tinh lắm. Đánh vài vòng cho rồng khỏe lên cấp 5.", hint = "Đạt cấp 5" },
		en = { title = "Grow a little more", line = "There are plenty of Sprout Imps at the Forest Edge. Play a few rounds and reach level 5.", hint = "Reach level 5" },
	},
	m07_egg2 = {
		vi = { title = "Quả trứng thứ hai", line = "Một con rồng chưa đủ. Ra sảnh Trống Đồng quay thêm trứng, mang về chuồng ấp.", hint = "Có con rồng thứ hai" },
		en = { title = "A second egg", line = "One dragon is not enough. Spin another egg at the Drum Plaza and hatch it at your nest.", hint = "Own a second dragon" },
	},
	m08_companion = {
		vi = { title = "Rồng phụ đồng hành", line = "Rồng thứ hai sẽ đi theo và học hỏi cùng cháu, nhận nửa kinh nghiệm. Cần rồng chính cấp 8.", hint = "Đặt rồng phụ" },
		en = { title = "A partner dragon", line = "The second dragon follows and learns with you, earning half your experience. Needs main dragon level 8.", hint = "Set a companion dragon" },
	},
	m09_brook = {
		vi = { title = "Suối Đom Đóm", line = "Đom đóm bay nhiều nhất ở suối. Lối đó có Cú Mộc, cẩn thận vệt đỏ dưới đất.", hint = "Tới Suối Đom Đóm" },
		en = { title = "Firefly Brook", line = "The fireflies gather at the brook. Wood Owls live there; watch for red marks on the ground.", hint = "Reach Firefly Brook" },
	},
	m10_owls = {
		vi = { title = "Cú Mộc", line = "Cú Mộc lao rất nhanh, nhưng luôn báo trước. Lướt sang bên khi thấy vệt đỏ.", hint = "Thanh tẩy 15 Cú Mộc" },
		en = { title = "Wood Owls", line = "Wood Owls dive fast but always telegraph it. Dash aside when you see the red mark.", hint = "Purify 15 Wood Owls" },
	},
	m11_deep = {
		vi = { title = "Vào Rừng Sâu", line = "Rừng Sâu tối hơn, quái cũng trâu hơn. Đi cùng bạn sẽ vui hơn nhiều.", hint = "Tới Rừng Sâu" },
		en = { title = "Into the Deep Forest", line = "The Deep Forest is darker and its monsters tougher. It is more fun with friends.", hint = "Reach the Deep Forest" },
	},
	m12_elite = {
		vi = { title = "Tre Trăm Đốt", line = "Con tre già này giữ Nhựa Thiêng. Đứng ngoài vòng gai, chui qua khe hở mà né.", hint = "Hạ 1 Tre Trăm Đốt" },
		en = { title = "Hundred-Knot Bamboo", line = "This old bamboo guards Sacred Sap. Slip through the gaps in its thorn ring.", hint = "Defeat 1 Hundred-Knot Bamboo" },
	},
	m13_evolve = {
		vi = { title = "Rồng lớn lên", line = "Cấp 20, đủ lá tre và nhựa thiêng rồi. Cho rồng tiến hóa đi, nó sẽ biết bay.", hint = "Tiến hóa rồng" },
		en = { title = "A dragon grows up", line = "Level 20, with bamboo leaves and sacred sap in hand. Evolve your dragon and it will learn to fly.", hint = "Evolve your dragon" },
	},
	m14_boss = {
		vi = { title = "Mộc Tinh", line = "Cây cổ thụ nghìn năm đã bị giấc mơ dữ chiếm lấy. Cả làng trông vào các cháu.", hint = "Cùng bạn hạ Mộc Tinh" },
		en = { title = "The Wood Spirit", line = "The thousand-year tree has been taken by a bad dream. The whole village counts on you.", hint = "Defeat the Wood Spirit with friends" },
	},
}

QuestText.evolve = {
	vi = { title = "Tiến hóa lần 1", level = "Đạt cấp 20", kills = "Thanh tẩy quái", elites = "Hạ tinh anh", LaTre = "Lá Tre", NhuaThieng = "Nhựa Thiêng", where = "Lá Tre rớt từ quái rừng; Nhựa Thiêng rớt từ Tre Trăm Đốt và Mộc Tinh" },
	en = { title = "First evolution", level = "Reach level 20", kills = "Purify monsters", elites = "Defeat an elite", LaTre = "Bamboo Leaf", NhuaThieng = "Sacred Sap", where = "Bamboo Leaves drop from forest monsters; Sacred Sap from Hundred-Knot Bamboo and the Wood Spirit" },
}

function QuestText.get(id: string, language: string?): Entry?
	local e = entries[id]
	return if e then (if language == "en" then e.en else e.vi) else nil
end

function QuestText.has(id: string): boolean
	return entries[id] ~= nil
end

return QuestText
