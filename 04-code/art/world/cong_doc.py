"""Sinh art/world/CONG-TRINH.md từ hộp bao thật của mesh. python art/world/cong_doc.py"""
import sys, os, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bbox import info
H = os.path.dirname(os.path.abspath(__file__))
BOX = {
 'PagodaTower': [(0, 3.5, 0, 43, 7, 43), (0, 31, 0, 25, 48, 25), (0, 78, 0, 17, 46, 17), '(bậc bốn mặt: nêm dốc từ (0,0,27) lên (0,7,19), rộng 9)'],
 'GateGrand': [(-30, 17.5, 0, 30, 35, 22), (30, 17.5, 0, 30, 35, 22), (0, 32, 0, 30.4, 4, 22), (0, 36, 0, 92, 2.4, 24), '(lối đi giữa x -15..15, y 0..30, xuyên suốt z: ĐỂ TRỐNG 30x30)'],
 'WallSeg': [(0, 9.9, 0, 60, 19.8, 9), '(mặt đi trên tường y = 19,8, lan can ngoài (z+) cao thêm)'],
 'WallTower': [(0, 10.5, 0, 16, 21, 16), (0, 27, 0, 11, 12, 11)],
 'CommunalHouse': [(0, 1.2, 0, 44, 2.4, 22), (0, 8.4, 0, 34, 12, 17), (0, 21, 0, 50, 13, 27)],
 'Temple': [(0, 2.4, -5.7, 50, 4.8, 38.6), (0, 13, -8, 22, 17, 18), (0, 30, -8, 10, 24, 8), '(bậc lên mặt tiền: nêm dốc từ (0,0,25) lên (0,4.8,14), rộng 12)'],
 'StoneBridge': ['mặt cầu: sáu tấm dốc theo vòm, StructureKit.EXTRA dựng'],
 'StiltHouse': [(0, 5.8, 0, 24, .8, 14), (0, 12.6, -1.2, 19, 12.8, 13)],
 'ChamTower': [(0, 2.1, 0, 20, 4.2, 20), (0, 16, 0, 13, 24, 13), (0, 42, 0, 7.5, 28, 7.5)],
 'ChamGreat': [(0, 4, 0, 42, 8, 42), (0, 24.5, 0, 29, 33, 29), (0, 62, 0, 19, 44, 19), (0, 16.5, 17.5, 13, 24, 13), '(bậc trước: nêm dốc từ (0,0,31) lên (0,8,22), rộng 8)'],
 'Lighthouse': [(0, 4.7, 0, 31, 9.4, 31), (0, 57, 0, 18, 95.2, 18), (0, 118, 0, 19, 27, 19)],
 'DragonStatue': [(0, 4.9, 0, 23, 9.8, 23), (0, 36, 1, 14, 52, 16)],
 'DrumMonument': [(0, 3, 0, 46, 6, 46), (0, 22, 0, 40, 32, 40)],
 'WaterPavilion': [(0, 1.1, 0, 26, 2.2, 26), (0, 12, 0, 20, 20, 20)],
 'StoneLantern': [(0, 4.5, 0, 4.2, 9, 4.2)],
 'PineTree': [(0, 12, 0, 2.4, 24, 2.4)],
 'GateRuin': [(0, 1.8, 0, 30, 3.6, 8), (-10.5, 11, 0, 3.6, 20, 3.6), (10.5, 8, 0, 3.6, 14, 3.6), (-5, 17.8, 0, 13.4, 2.4, 3.2)],
 'CliffStairs': ['mặt dốc: hộp xoay quanh trục X góc 26,6 độ, tâm (0, 10, 0), cỡ (11,8 x 1 x 44,7), đầu thấp ở z = +20', (-9.5, 8, 0, 5, 16, 40), (9.5, 8, 0, 5, 16, 40)],
}
FAR = {'PagodaTower': 1, 'GateGrand': 1, 'WallTower': 1, 'ChamTower': 1, 'ChamGreat': 1, 'Lighthouse': 1, 'DragonStatue': 1, 'DrumMonument': 1, 'CommunalHouse': 1, 'Temple': 1, 'StoneBridge': 1, 'WaterPavilion': 1}
VIEW = {'PagodaTower': 1400, 'GateGrand': 1400, 'WallSeg': 600, 'WallTower': 700, 'CommunalHouse': 800, 'Temple': 1000, 'StoneBridge': 700, 'StiltHouse': 450, 'ChamTower': 1000, 'ChamGreat': 1500, 'Lighthouse': 1500,
        'DragonStatue': 900, 'DrumMonument': 800, 'WaterPavilion': 700, 'StoneLantern': 260, 'PineTree': 450, 'GateRuin': 450, 'CliffStairs': 600}
NEAR = {k: max(150, VIEW[k] // 3) for k in FAR}
OLD = {'GateTop': (5598, 237), 'Junk': (818, 36), 'Stele': (649, 45), 'StairDragon': (1586, 98), 'Brazier': (264, 10), 'TreeA': (164, 9), 'TreeB': (238, 12), 'Banyan': (1676, 78), 'Mother': (8874, 795),
       'DrumStar': (192, 8), 'DrumLac': (364, 14), 'DrumDeer': (336, 12), 'DrumBoat': (702, 26), 'DrumGeo': (153, 6)}
o = ['# Công trình Việt Nam (nhóm congtrinh)', '', 'Sinh tự động bằng `art/world/cong_doc.py` từ file MeshData thật. Đơn vị stud. Toạ độ mesh: gốc ở chân giữa vật (x, z giữa hộp bao, y thấp nhất = 0), mặt trước +Z. Hộp va chạm ghi theo toạ độ mesh `(tâm x, tâm y, tâm z, rộng x, cao y, sâu z)`, sai số khoảng 1 stud.',
     '', 'Lưu ý MeshLoader đặt gốc MeshPart ở TÂM hộp bao, không phải ở chân: khi đặt vào cảnh phải cộng nửa chiều cao (cột "tâm hộp bao y") hoặc dùng phần `center` MeshLoader trả về.', '',
     '## Mesh mới', '', '| Tên | Cỡ bao thật (R x C x S) | Tâm hộp bao y | Tam giác | Mesh xa (tam giác) | Bán kính nhìn đề xuất | Chuyển sang bản xa |', '|---|---|---|---|---|---|---|']
for k in BOX:
    lo, hi, t, sz = info('World' + k); s = hi - lo; far = ''
    if k in FAR: far = str(info('World' + k + 'Far')[2])
    o.append(f'| World{k} | {s[0]:.1f} x {s[1]:.1f} x {s[2]:.1f} | {(lo[1] + hi[1]) / 2:.1f} | {t} | {far or "-"} | {VIEW[k]} | {NEAR[k] if k in FAR else "-"} |')
o += ['', 'Mesh xa `<Tên>Far`: cùng cỡ bao, cùng dáng và màu, không có hộp va chạm riêng (dùng hộp của bản gần).', '', '## Hộp va chạm đề xuất', '']
for k, B in BOX.items():
    o.append(f'### World{k}')
    for b in B: o.append('- ' + (b if isinstance(b, str) else f'({b[0]:.1f}, {b[1]:.1f}, {b[2]:.1f}) cỡ ({b[3]:.1f}, {b[4]:.1f}, {b[5]:.1f})'))
    o.append('')
o += ['## Mesh cũ đã nâng cấp (giữ tên, hộp bao, gốc)', '', '| Tên | Tam giác trước | sau | KB trước | sau | Cỡ bao |', '|---|---|---|---|---|---|']
for k, (t0, kb0) in OLD.items():
    lo, hi, t, sz = info('World' + k); s = hi - lo; o.append(f'| World{k} | {t0} | {t} | {kb0} | {sz // 1024} | {s[0]:.1f} x {s[1]:.1f} x {s[2]:.1f} |')
o += ['', '## Mặt trống quảng trường', '', 'Giữ tên mesh, tâm, bán kính ngoài (60) và cách đặt của SceneList: sao 1 bản, Lạc 6, Hươu 6, Thuyền 8, Hình học 12. Có thể phóng 1,25 lần. Tổng tam giác khi ghép đủ: ' + str(sum([0]) or '') ]
d = {k: info('World' + k)[2] for k in ('DrumStar', 'DrumLac', 'DrumDeer', 'DrumBoat', 'DrumGeo')}
tot = d['DrumStar'] + 6 * (d['DrumLac'] + d['DrumDeer']) + 8 * d['DrumBoat'] + 12 * d['DrumGeo']
o[-1] = o[-1].replace('Tổng tam giác khi ghép đủ: ', f'Tổng tam giác khi ghép đủ: {tot} (hạn 24.000).')
o += ['', '### Số cần đổi bên map (vòng 2, mặt trống phẳng hơn)', '', '- `WorldLayout.Plaza.DrumStep = 0.1` (cũ 0.055), `DrumTop0 = -0.36` giữ nguyên, `DrumLift = 0` (mesh đã tự nâng 0,07 so với đĩa).', '- `YardBuilder` đĩa `TamTrong`: mặt trên = `DrumTop0 + 10 * DrumStep` = 0.64 (cũ 0.3).', '- `SceneList`: mọi mesh WorldDrumStar/Lac/Deer/Boat/Geo đặt ở `CFrame.new(0, 0, 0)` (bỏ các số 0.17, 0.05, -0.05, -0.17 và lift); chỉ xoay quanh trục Y như cũ.', '- Gờ họa tiết nổi 0,10 đến 0,20 stud, mặt trên phẳng; ảnh Studio: anh\\congtrinh\\studio\\.', '']
o += ['', 'Cao độ nền từng vành khớp các đĩa Part của YardBuilder (xem `TOPS` trong `art/world/drum.py`); nếu đổi cao độ đĩa thì sửa bảng đó rồi dựng lại.', '']
open(os.path.join(H, 'CONG-TRINH.md'), 'w', encoding='utf-8', newline='\n').write('\n'.join(o))
print('ok', tot)
