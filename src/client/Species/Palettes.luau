--!strict
-- Palettes: bảng màu của 20 loài. Chỉ có dữ liệu, không đụng tới Roblox nên kiểm thử được bằng lune.
-- Ba mã màu liền nhau = sáng, vừa, tối. SOURCE là màu gốc đang nằm trong mesh, SPECIES là màu mới của từng loài.
export type Source = {
	body: string, belly: string, line: string, sock: string?,
	mane: { string }, fin: { string }, scale: string, horn: string, tip: string, claw: string,
	whisk: string, ear: string, blush: string, ink: string, iris: string, white: string,
	mark: string, mark2: string, extra: string?, collar: { string }?, lid: string?, adultScale: string?,
	cloth: string,
}
export type Species = {
	body: string, belly: string, line: string, sock: string,
	mane: { string }, -- bốn dải gốc -> ngọn
	fin: { string }?, scale: string?, horn: string, tip: string, whisk: string?,
	ear: string, blush: string, ink: string, iris: string, white: string?,
	mark: string, mark2: string, extra: string, collar: { string }?, lid: string?,
	metal: string, -- đồng / vàng / bạc / sắt / ngọc của phụ kiện
	silk: string, -- màu dây, dải lụa
}

local Palettes = {}

Palettes.ELEMENTS = { "Fire", "Ice", "Storm", "Wind" }
Palettes.RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
-- Màu ánh sáng độ hiếm: trắng, xanh, tím, vàng; Thần thoại xoay cầu vồng
Palettes.RARITY_LIGHT = { Common = "FFFFFF", Rare = "4FB4FF", Epic = "B45CFF", Legendary = "FFC42E", Mythic = "FF6FA8" } :: { [string]: string }

Palettes.SOURCE = {
	Fire = {
		body = "FFA468 FF7B47 DE4F35", belly = "FFF4CB FFE4A0 F2B96B", line = "D9874C", sock = "E8553A C73A2E 9C2430",
		mane = { "C5342F AE2530 8A1A2C", "F0502F D93A2B B32A2D", "FF8A35 FF7A2F E2542B", "FFD65C FFC23D FF9F33" },
		fin = { "D93A2B C9302C A3242C", "FF7A2F F25F2D D3452B", "FFD25A FFC23D FF9F33" },
		scale = "FFB675 FF9254 C9442F", adultScale = "FFE38A FFC24A C9442F",
		horn = "FFF3CF F7D696 D9A05F", tip = "E8803E", claw = "FFF3D6", whisk = "FFD25A FFB03A F0802F",
		ear = "FFC59A", blush = "FF5F5A", ink = "4A1420", iris = "6E1022 D8382C FFB63C FFE680", white = "E6BFB8",
		mark = "FFE27A", mark2 = "C9302C", cloth = "2C3479 FFD34F FFF4DC E23B3B C92F35",
	},
	Wind = {
		body = "A4F0DA 62D9BF 2FAAA0", belly = "FCFFF8 E6F8EC AFDFD3", line = "6FBFB2",
		mane = { "5FD6C6 2CB0A6 198686", "C4F8E8 7BE0CF 3BB4AB", "F2FFFB B2F0E2 66CFC2", "FFFFFF D4FAEF 8FE0D3" },
		fin = { "2FAFA6 1E9C94 167C7C", "8FEBD6 63D3C0 38AFA6", "F4FFFB D8FFF1 A0E6D8" },
		scale = "CFFBEC 93E8D4 23958F", adultScale = "F4FFD0 D2F29A 23958F",
		horn = "FBFFE6 DDEBA6 A3BE6B", tip = "8DB84E", claw = "F6FFE8", whisk = "FFFFFF D8FFF1 8FE3D3",
		ear = "FFD0CF", blush = "FF9A9E", ink = "0F3D46", iris = "0B3550 148E9E 4FE0B0 E4FFA0", white = "B9C6DA",
		mark = "FFFFFF", mark2 = "7BE0CF", extra = "F0FAAE BFE36B 7DB548", cloth = "C23A4E FFE07A FFF8E6 1C6E74 8E2440",
	},
	Ice = {
		body = "D9F4FF 93D5F6 5296D3", belly = "FFFFFF EDF3FF C3CBF0", line = "A3B3E4", sock = "FFFFFF E3F4FF A2C0EA",
		mane = { "7FC3F0 5AA5E0 3E7FC4", "CDEEFF 9AD3F6 6CAEE4", "F4FCFF D3E9FF A9BCF0", "FFFFFF E6E0FF C3B8F8" },
		fin = { "7FC3F0 5AA5E0 3E7FC4", "E4F6FF B9E0FA 86B4EA", "FFFFFF E0DAFF BDB2F6" },
		scale = "EAF9FF C4E9FC 4C8CCB", adultScale = "FFFFFF DAD2FF 4C8CCB",
		horn = "FFFFFF E8EEFF B4BEEC", tip = "A99BF0", claw = "F7F9FF", whisk = "FFFFFF E3F3FF B0C8F0",
		ear = "E3DBFF", blush = "FFA3C4", ink = "16305C", iris = "4A4FB4 8C8AF0 8FD3FF EAFBFF", white = "B9C6F2",
		mark = "FFFFFF", mark2 = "A99BF0", collar = { "FFFFFF E9F0FF BCC8F0", "F4F7FF DCE6FF B4C2EE" }, lid = "CFC7FF B7ACF6 9A90E6",
		cloth = "7A2E6E FFD879 FFF6EA E8596F 4E1F55",
	},
	Storm = {
		body = "B69CFF 8E6BE8 5B3BB0", belly = "FFF9CF FFEE9C EBC257", line = "CF9F3C",
		mane = { "6F4CCB 5B3BB0 40288A", "FFD445 FFC233 E8982C", "FFEE74 FFDD48 F5B53A", "FFFDDC FFF49C FFDA5A" },
		fin = { "5B3BB0 4A2F98 35217A", "FFD23E FFBE30 E3932C", "FFF4A0 FFE45C F5B93E" },
		scale = "CBB8FF A98CF6 50329F", adultScale = "FFF4A0 FFDD48 50329F",
		horn = "FFF9DC F3E2A8 C9A565", tip = "C8F04A", claw = "FFFAE0", whisk = "FFF08A FFD640 F0A93A",
		ear = "FFD9E8", blush = "FF7FB4", ink = "24124F", iris = "3A1C86 8B4FE6 FFC93A FFF59A", white = "CBBCEB",
		mark = "FFD640", mark2 = "4A2F98", extra = "FFE45C FFC93A E09A2C", cloth = "1F5E5A FFE45C FFFBE6 E8506A 123F42",
	},
} :: { [string]: Source }

-- Rồng Trưởng thành dùng bảng gốc trầm và nhiều giáp hơn (chép từ art/adult/build_adult.py)
Palettes.ADULT = {
	Fire = {
		body = "FF8A45 EA5A2C B3302A", belly = "FFEDB4 FFCF73 D98A3C", line = "7A2420", sock = "9C2A28 7A1D24 54131F", mane = { "8E1E28 741724 54101E", "D9362B BE2A2A 8E1E28", "FF7A2F F25F2A C43D29", "FFD65C FFC23D F58F2F" }, fin = { "A3242C 8A1B28 641320", "F0502F D93A2B A3242C", "FFD25A FFB636 F0802F" }, scale = "FFC24A F08A33 8A1E26", plate = "B32B2C 8E1F28 5E1420", rim = "FFE48A FFC23D C9772A", glow = "FFF1B8", glow2 = "FFC23D", horn = "FFE9B8 E2B06A 9A5A38", tip = "4A1420", claw3 = "FFF3D6 E8C48C 8A4A38", claw = "FFF3D6", whisk = "FFD25A FFB03A D9632B", ear = "7A1D24", blush = "7A1D24", ink = "4A1420", iris = "E2471F FF9A2A FFD84A FFFBD0", sclera = "3A0D18", white = "3A0D18", mark = "FFF1B8", mark2 = "FFC23D", cloth = "232A66 FFD34F FFF4DC E23B3B FFD34F A3242C 7A3B2A 5C2A22 3E1A1A F2D08A B9843C 6B4423 7A1C30 3E0D1E D9505E 8E2436 FFFBEA E2CFA0 3B2513",
	},
	Wind = {
		body = "7FE6CE 36BFA9 16807E", belly = "FAFFF4 D6F3E2 8CC9BC", line = "1A6E70", sock = "1E8F8A 13686B 0F474F", mane = { "1B8A86 126C6E 0E4E55", "5FD6C6 2CB0A6 157F7E", "C9FBEC 8BE6D4 3BB4AB", "FFFFFF DDFCF2 86DCCD" }, fin = { "1B8A86 126C6E 0E4E55", "5FD6C6 35B9AC 1A8784", "FFFFFF CFF9EC 7FD8C8" }, scale = "D9FFF1 7FE3D0 125E63", plate = "1E7F80 12595F 0C3C46", rim = "F6FFB8 CBE86A 7DA83E", glow = "F4FFFB", glow2 = "A9F5DC", horn = "FBFFE0 CFE08E 7C9A48", tip = "0F3D46", claw3 = "FBFFEE D6E8C4 5F8F78", claw = "FBFFEE", whisk = "FFFFFF D8FFF1 7FD3C3", ear = "12595F", blush = "12595F", ink = "0F3D46", iris = "14A08C 4FE0B0 C8FF7A FBFFD8", sclera = "08262E", white = "08262E", mark = "F4FFFB", mark2 = "A9F5DC", extra = "F0FAAE BFE36B 7DB548", cloth = "A32A42 FFE07A FFF8E6 0F4E56 FFE07A 6E1A36 6E4A34 523427 36211E F2D08A B9843C 6B4423 7A1C30 3E0D1E D9505E 8E2436 FFFBEA E2CFA0 3B2513",
	},
	Ice = {
		body = "A9E2FF 5DB2EA 2E72BC", belly = "FFFFFF E4EEFF A9B8E6", line = "3A5FA6", sock = "3E78C6 2C579E 1D3B74", mane = { "3E86C9 2C66AC 1E4788", "8FD6FA 5DB2EA 3178BE", "E2F6FF B4DFFA 7299DE", "FFFFFF E4DEFF A99BF0" }, fin = { "3E86C9 2C66AC 1E4788", "C6ECFF 8CCBF3 5C8EDB", "FFFFFF DAD2FF A99BF0" }, scale = "F4FBFF B4DFFA 234F94", plate = "4E7FD0 2F57A6 1B346E", rim = "FFFFFF D9DCFF 8F8BE0", glow = "F7FEFF", glow2 = "C9C2FF", horn = "FFFFFF CFE4FF 7C90D8", tip = "6E5FD0", claw3 = "FFFFFF D6E2FF 6E86CC", claw = "FFFFFF", whisk = "FFFFFF DCEBFF 94AEE6", ear = "2F57A6", blush = "2F57A6", ink = "16305C", iris = "5B7BF0 7FC8FF C6F4FF FFFFFF", sclera = "0C1B3C", white = "0C1B3C", mark = "F7FEFF", mark2 = "C9C2FF", cloth = "5E2360 FFD879 FFF6EA D94C6A E4E0FF 38184A 5B4A7A 42345E 2A2142 F2D08A B9843C 6B4423 7A1C30 3E0D1E D9505E 8E2436 FFFBEA E2CFA0 3B2513",
	},
	Storm = {
		body = "A88AFA 7A54DB 46299E", belly = "FFF9CF F6DC84 C49544", line = "5B3680", sock = "46309A 33207A 22145A", mane = { "4B2FA0 371F82 251262", "FFC93A F2A92B B8701F", "FFE45C FFCB35 E0902A", "FFFDDC FFF08A FFC93A" }, fin = { "4B2FA0 371F82 251262", "FFC93A F2A92B C07A22", "FFF9C0 FFE45C F2B136" }, scale = "D9C8FF A98CF6 33207A", plate = "4A2F9C 321C78 201052", rim = "FFF08A FFC93A B8781F", glow = "FFFBD6", glow2 = "C8F04A", horn = "FFF6D0 DDBE78 8A6640", tip = "C8F04A", claw3 = "FFFAE0 E6D29A 6A4C8A", claw = "FFFAE0", whisk = "FFF08A FFD640 D98E2C", ear = "321C78", blush = "321C78", ink = "24124F", iris = "E89A1C FFD640 E8FF5A FFFFE8", sclera = "160A34", white = "160A34", mark = "FFFBD6", mark2 = "C8F04A", cloth = "164A4A FFE45C FFFBE6 D93F5E C8F04A 0E2F36 4A3560 352449 221634 F2D08A B9843C 6B4423 7A1C30 3E0D1E D9505E 8E2436 FFFBEA E2CFA0 3B2513",
	},
} :: { [string]: any }

Palettes.SPECIES = {
	--------------------------------------------------------------- LỬA
	-- Đuốc Tre: thân tre xanh, chân cháy sém, bờm là ngọn đuốc đang cháy
	FireRare = {
		body = "CDE88F 98C855 5E9140", belly = "FFF8D6 FFEDB0 E8C06C", line = "A9B24E", sock = "7A5232 5B3A26 3D251B",
		mane = { "A33A1E 86281B 5E1A18", "FF7038 E94A26 B83023", "FFAE40 FF8F2C EE6426", "FFF08F FFDB52 FFB035" },
		scale = "E6F5AE BFE07C 527F39", horn = "FFF3BE E6CF7C AE8A41", tip = "FF7A2F",
		ear = "FFE0A0", blush = "FF8456", ink = "2C2A14", iris = "6A1D12 E0562B FFC03C FFF3A0",
		mark = "FFD65C", mark2 = "E94A26", extra = "FFE9A0 F2B950 B87A2C", metal = "F6CE74 D29A3E 8A5722", silk = "FF6B4A E0402F 9C2226",
	},
	-- Lò Đồng: đồng sẫm như lò đúc trống, vảy phủ gỉ xanh, bụng và ngọn bờm là đồng nóng chảy
	FireEpic = {
		body = "D9A066 A9703F 6C4129", belly = "FFF0A0 FFCB4A FF9330", line = "D8571F", sock = "5FB09A 3D8877 265F5A",
		mane = { "3E8878 2C6A62 1D4C4B", "79CDB4 4FA994 2F7D72", "FFB347 FF8A2B E0561F", "FFF6B0 FFDF5A FFB02E" },
		scale = "9FE0CB 63BBA4 4A2C1E", horn = "FFE5A0 E0AF58 9A6A30", tip = "63BBA4",
		ear = "FFC27A", blush = "FF7A3C", ink = "2B1710", iris = "7A2208 F07A1E FFC83C FFF7B8",
		mark = "FFDF5A", mark2 = "2C6A62", extra = "FFDF8A E0A848 96682E", metal = "8FD8C2 4FA38F 2A6A62", silk = "FFB347 F2811F B14A17",
	},
	-- Nhật Thực: thân gần như đen, vành hào quang vàng cháy quanh bờm và bụng
	FireLegendary = {
		body = "5A4568 372944 1C1429", belly = "FFE9A0 F9BC45 D97B1E", line = "7A2F1C", sock = "3A2A44 241A30 140E1F",
		mane = { "5C1F33 3C1428 240C1C", "F2702A CC4320 8A2620", "FFC044 FF9A26 E2671E", "FFFBDC FFE88A FFC23E" },
		scale = "8A6CA0 FFB93A 1C1429", horn = "FFEFB0 EBBB58 A3722C", tip = "FFF4B8",
		ear = "C9663A", blush = "E8552E", ink = "150C1C", iris = "5A0F12 E2571C FFC530 FFFCD0",
		mark = "FFC83E", mark2 = "150C1C", extra = "FFE58A F0AE3E A8691F", metal = "FFEFA0 F6BE3A B07720", silk = "4A2C5E 2C1A3C 180D24",
	},
	-- Lạc Hồng: đỏ son và vàng ròng, bờm như lông chim Lạc
	FireMythic = {
		body = "FF7A6A DB2B3D 8F1433", belly = "FFF6CE FFE08A F0AE42", line = "D0752C", sock = "FFE07A F2B233 B97A1E",
		mane = { "C22238 961630 640C28", "FFC83A F0A01E BE6D17", "FFE36A FFC92E EE9A20", "FFFFF0 FFF6C2 FFDD70" },
		scale = "FFEFA0 FFC93A 8F1433", horn = "FFF6C4 FFD75E D0922A", tip = "DB2B3D",
		ear = "FFD9A0", blush = "FFB04A", ink = "3E0A1E", iris = "7A0A1E E8362C FFC93A FFFAC8",
		mark = "FFE27A", mark2 = "8F1433", extra = "FFEFA0 FFC93A C98A24", metal = "FFF2A8 FFC83A C08322", silk = "FF6A5E D8263A 8A1030",
	},
	--------------------------------------------------------------- BĂNG
	-- Tuyết Sa Pa: thân tuyết trắng, bờm chàm thổ cẩm, ngọn hồng hoa đào
	IceRare = {
		body = "FFFFFF EEF3FB B4C3DE", belly = "FFFFFF FFF3F6 F2C9D6", line = "EFA9BF", sock = "4F67AE 34478A 222E63",
		mane = { "4F67AE 34478A 222E63", "7F9BDC 5673C2 3B529A", "FFD3E0 FFA9C3 E67FA2", "FFFFFF FFE6EE FFBDD0" },
		scale = "FFFFFF FFDCE6 93A6CC", horn = "FFFFFF F1E4E8 C6AEBC", tip = "FF8FB0",
		ear = "FFC2D3", blush = "FF86A8", ink = "1C2550", iris = "232C72 4A66C8 FF9EC0 FFE9F2",
		mark = "5673C2", mark2 = "FF7FA5", extra = "FFD3E0 FFA9C3 E67FA2", collar = { "FFFFFF FFF6F9 E3CEDD", "FFFFFF F3F5FC C6CFE6" }, lid = "FFD9E5 FFB9CE E892AE",
		metal = "FFFFFF D5DCEA 8E9BB8", silk = "FF9DB9 E8638C A93564",
	},
	-- Thạch Nhũ: đá hang tím xám, măng đá màu kem, ngọn phát sáng ngọc lam
	IceEpic = {
		body = "9A94C8 6A629E 413A70", belly = "FFF9E6 EFE2C2 C4AE92", line = "A48F7E", sock = "F3E7CC D8C5A4 A38C78",
		mane = { "6A5E96 4C4279 332B58", "E2D2B4 C2AD91 8F7C72", "8FF2E6 4FD5CF 2B9FAA", "FFFFFF CFFFF6 86EBDF" },
		scale = "C9C3EC 8C83C0 322B5A", horn = "FFFBEA EADBBB B39C82", tip = "5DE6DA",
		ear = "D9C6F2", blush = "E58FC4", ink = "231B44", iris = "1E4668 25A3B4 7FF5E4 F2FFFA",
		mark = "A6FFF2", mark2 = "4C4279", extra = "A6FFF2 5DE6DA 2FA6AE", collar = { "FFFBEA EFE2C6 BFAA94", "F8EED6 E0CFB0 AE9886" }, lid = "C2BBEA A198D6 7C73B4",
		metal = "FFF0CC D9BE8E 8C7356", silk = "A6FFF2 4FD5CF 2590A0",
	},
	-- Trăng Lạnh: đêm xanh thẫm, bờm bạc, ngọn ánh trăng vàng nhạt
	IceLegendary = {
		body = "5D74C4 32438F 1A2359", belly = "FFFFFF E4EAFB A9B5DE", line = "7F8FC8", sock = "E9EEFF BCC7EC 8592C6",
		mane = { "3B4F9E 27367A 171F50", "BFD0FF 8EA4E6 5D73BD", "FFFFFF E1E8FF AEBBE8", "FFFFFF FFF9D6 F2DF9A" },
		scale = "A9BEFF FFF4C0 171F50", horn = "FFFFFF E8ECF8 A7B0D0", tip = "FFF1A8",
		ear = "A9B5F2", blush = "8E8BF0", ink = "0E1436", iris = "1B2A78 5F83E8 FFF0A0 FFFFF0",
		mark = "FFF6C4", mark2 = "8EA4E6", extra = "FFFBE0 FFEFA6 D9BE66", collar = { "FFFFFF E6ECFF A4B1DE", "F6F8FF CFD9FA 8E9DD0" }, lid = "7F96E6 5A70C4 3E509C",
		metal = "FFFFFF D3DCF4 7F8DB8", silk = "E6ECFF AEBCEE 6C7EC0",
	},
	-- Hàn Ngọc: ngọc bích xanh sâu, vân ngọc trắng, bờm băng trong
	IceMythic = {
		body = "7FEDC0 28B688 0F7460", belly = "FFFFFF E9FFF4 A8E2CC", line = "6CCBAA", sock = "FFFFFF D9FBEE 8FD8C2",
		mane = { "1FA17C 11796A 0B5552", "A6F5DC 5EDDB9 2AA993", "F6FFFF C9F8F4 7FDCD6", "FFFFFF FFF6D0 F4D67A" },
		scale = "E8FFF4 A6F5DC 0E6A59", horn = "FFFFFF E2FFF2 9BDCC4", tip = "FFD75E",
		ear = "FFE6C2", blush = "FF9F9A", ink = "06332F", iris = "06524A 16A882 A8FFD8 FFFFF0",
		mark = "FFE48A", mark2 = "0F7460", extra = "FFF2B0 FFD75E C99A34", collar = { "FFFFFF E9FFF6 9ADCC6", "FFFDF0 FFF0BE E2C46E" }, lid = "A6F5DC 66DDB8 38B394",
		metal = "C2FFE2 5FDDAA 1F8F72", silk = "FFFFFF CFFBEA 7FD6BE",
	},
	--------------------------------------------------------------- SÉT
	-- Trống Hội: sơn son, mặt da trống kem, dây lụa vàng
	StormRare = {
		body = "F98AA0 D43E68 8F1F52", belly = "FFFBE8 FFEFC4 EBC78A", line = "D79A4A", sock = "FFE07A F6B73A B97A22",
		mane = { "9C2A66 7A1C54 551242", "FFD85A FFBE2E E58E22", "FFF08E FFDE48 F6B436", "FFFFF0 FFF7B8 FFE066" },
		scale = "FFC6CF F5899E 7F1A49", horn = "FFFBE4 F3DEAA C49A5E", tip = "49D6C8",
		ear = "FFE2C0", blush = "FFB14E", ink = "3A0C2C", iris = "5E0F48 D8347E FFCB3A FFF8B0",
		mark = "FFD640", mark2 = "7A1C54", extra = "FFE98A FFC93A D8902A", metal = "FFE08A DDA03C 8F5E24", silk = "7CF0E2 34C4B8 1B8088",
	},
	-- Mưa Giông: mây chì, bờm là vệt mưa xanh sáng, điểm chớp vàng
	StormEpic = {
		body = "9DB2CF 647B9F 3A4B6C", belly = "FFFFFF E4EEF7 AEC2D8", line = "7F97B8", sock = "47597B 2F3E5C 1E2941",
		mane = { "4A5F86 334466 212D49", "7FE3FF 3DBBEE 2587C4", "C9F7FF 83E2FC 45B2E2", "FFFFFF F0FDFF A8EBFF" },
		scale = "CBDCF0 97AECD 2E3D5B", horn = "FFFFFF DDE6F0 98A9C2", tip = "FFE74A",
		ear = "C9DDF5", blush = "8FA8F0", ink = "141D33", iris = "16386E 2F86D8 7FF0FF FFFFFF",
		mark = "FFE74A", mark2 = "212D49", extra = "FFF59A FFE43A D9A928", metal = "F2F6FC A9B7CA 5F6F88", silk = "9FF0FF 3DBBEE 1F78B4",
	},
	-- Bão Biển: xanh biển sâu, bờm bọt sóng trắng, vây san hô
	StormLegendary = {
		body = "3FA3B8 14647E 0A3A55", belly = "FFFBEA F7E4BC D9B27C", line = "C98B5E", sock = "FF9C82 F06A58 B53F48",
		mane = { "17718A 0D5470 083A54", "8FF0E2 45CDC8 1E98A6", "E9FFFA B0F4EA 5FD0CC", "FFFFFF FFFFFF BFF4EE" },
		fin = { "B53F48 8F2C40 6A1E36", "FF9C82 F06A58 C94A50", "FFE9D8 FFC4AC FF9C82" },
		scale = "A6F2E6 4FC3C4 083A54", horn = "FFFFFF FFE3D2 D99E8C", tip = "FF7A66",
		ear = "FFC4AC", blush = "FF8A76", ink = "05233A", iris = "053A56 0F8EA6 6FF5DC FFFFE0",
		mark = "FFD98A", mark2 = "083A54", extra = "FFF0B0 FFD05E D09336", metal = "FFF3C0 F0C860 A8803A", silk = "FFFFFF A8F0E8 45B8C0",
	},
	-- Thiên Lôi: thân vàng kim của thần sấm, bờm sét tím cháy tới trắng
	StormMythic = {
		body = "FFF2A0 FFC52E D68418", belly = "FFFFF4 FFF7D0 F2D27C", line = "D9962E", sock = "7B45E0 5A2BB8 3C1886",
		mane = { "5A2BB8 431C94 2C1068", "B06BFF 8A3CF2 5E22C0", "E9B4FF CC7CFF 9A48EC", "FFFFFF FBE9FF DDB0FF" },
		scale = "FFFFE0 FFE98A B4650F", horn = "FFFFF0 F0D8FF AE84DC", tip = "7B45E0",
		ear = "F7CCFF", blush = "FF8A5E", ink = "2E0F4C", iris = "3A0E8E 9238F0 FF9CF4 FFFFFF",
		mark = "8A3CF2", mark2 = "FFF7D0", extra = "C79AFF 9A55F5 6426C4", metal = "FFF8C0 FFD04A C88A20", silk = "D9A0FF 9A48EC 5A1FB0",
	},
	--------------------------------------------------------------- GIÓ
	-- Cánh Diều: diều giấy hồng, bờm dải lụa xanh trời và vàng, khung tre
	WindRare = {
		body = "FFD3DF FB9BBB C7628F", belly = "FFFFFF FFF8EE F0D6C8", line = "EFA6A6", sock = "6CC6F5 3F9FE0 2C71B4",
		mane = { "4FB4F0 2F8ADA 2264AC", "9FE0FF 63C2F7 3A96DC", "FFF3A8 FFDF55 F2B53A", "FFFFFF FFFBE0 FFE99A" },
		scale = "FFF0F4 FFC7D8 B4537F", horn = "FFFBE0 EED9A0 BD9A58", tip = "3F9FE0",
		ear = "FFF0B8", blush = "FF6F8E", ink = "4A1838", iris = "1E3F8E 3B8EE8 FFD65C FFFBD0",
		mark = "FFF3A8", mark2 = "2F8ADA", extra = "FFF1B0 F2CC6A B98E3E", metal = "FBE09A D9AE58 94692E", silk = "FFE86A FFC93A E09228",
	},
	-- Sóng Lúa: thân lúa chín vàng rơm, bờm cuộn là sóng lúa xanh
	WindEpic = {
		body = "FBEBAA E4C35E A67F2E", belly = "FFFFF0 FFF7D2 EAD79A", line = "CDB260", sock = "8FC24E 5F962F 3E6B24",
		mane = { "5F962F 437622 2C531B", "BFE36B 8CC341 5B932E", "F1FBB4 D3EC7E 9CC94C", "FFFFF4 FBFBC8 E4E68A" },
		scale = "FFFBD8 F6E08A 8F6A24", horn = "FFFFE6 EDE0A2 B79A56", tip = "5F962F",
		ear = "FFE2B4", blush = "FFA070", ink = "33290C", iris = "24480F 5F9A24 E4DB4A FFFFC4",
		mark = "FFFFE0", mark2 = "8CC341", extra = "D9F08C 9BCB46 5F8F2C", metal = "F2C878 C98F3C 7E5422", silk = "C6E878 7DB53A 487A22",
	},
	-- Mây Fansipan: thân mây trắng lúc bình minh, bờm chuyển hồng cam, chân núi xanh thẫm
	WindLegendary = {
		body = "FFFFFF FFF1E6 F0B9A0", belly = "FFFFFF FFFBF4 F6DCCB", line = "F2B79C", sock = "7E95CC 536AA8 37487E",
		mane = { "7E95CC 536AA8 37487E", "FFB9A8 FF8C82 D9616E", "FFE6B8 FFC987 F79A62", "FFFFFF FFF9DC FFE49A" },
		scale = "FFFFFF FFE1CB DE957E", horn = "FFFFF0 FFE3A6 D9A050", tip = "FF8C82",
		ear = "FFC4B4", blush = "FF8E86", ink = "2C2C58", iris = "2C3E86 7A74D8 FFAF78 FFF8D0",
		mark = "FFC05E", mark2 = "FF8C82", extra = "FFEFB0 FFD060 E09A36", metal = "FFF6C8 FFD766 CC9434", silk = "FFFFFF FFD9C6 F29E8E",
	},
	-- Phù Đổng: ngựa sắt Thánh Gióng, thân sắt xám, bờm tre đằng ngà vàng rực
	WindMythic = {
		body = "A7B2C2 66717F 3A424E", belly = "FFF3C4 FFD873 E89C36", line = "B8641F", sock = "525C69 383F4A 22272F",
		mane = { "A57A1E 7E5A17 573C12", "FFCF3E E8A81E B47516", "FFEC7E FFD63C F0A926", "FFFFEE FFF8C0 FFE26A" },
		scale = "DDE4EC FFD04A 2C333D", horn = "FFFBD0 FFDE6A C8902A", tip = "FF7A2F",
		ear = "FFC98A", blush = "FF8A4A", ink = "161A22", iris = "7A2A08 F0801C FFD63C FFFFD8",
		mark = "FFD63C", mark2 = "FF7A2F", extra = "FFF08E FFCB32 B98218", metal = "C6D0DC 7C8897 414A57", silk = "FF9A4A EE5A26 A3301C",
	},
} :: { [string]: Species }

-- Màu dùng chung khi dựng mesh phụ kiện (art/species/orn.py dùng đúng các mã này)
Palettes.ORNAMENT = { metal = "F6CE74 D29A3E 8A5722", silk = "F2645A D8323C 961E30", ink = "2E1A16" }

return Palettes
