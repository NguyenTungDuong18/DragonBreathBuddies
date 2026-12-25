# Công trình Việt Nam (nhóm congtrinh)

Sinh tự động bằng `art/world/cong_doc.py` từ file MeshData thật. Đơn vị stud. Toạ độ mesh: gốc ở chân giữa vật (x, z giữa hộp bao, y thấp nhất = 0), mặt trước +Z. Hộp va chạm ghi theo toạ độ mesh `(tâm x, tâm y, tâm z, rộng x, cao y, sâu z)`, sai số khoảng 1 stud.

Lưu ý MeshLoader đặt gốc MeshPart ở TÂM hộp bao, không phải ở chân: khi đặt vào cảnh phải cộng nửa chiều cao (cột "tâm hộp bao y") hoặc dùng phần `center` MeshLoader trả về.

## Mesh mới

| Tên | Cỡ bao thật (R x C x S) | Tâm hộp bao y | Tam giác | Mesh xa (tam giác) | Bán kính nhìn đề xuất | Chuyển sang bản xa |
|---|---|---|---|---|---|---|
| WorldPagodaTower | 54.0 x 110.0 x 54.0 | 55.0 | 19210 | 308 | 1400 | 466 |
| WorldGateGrand | 90.0 x 60.0 x 26.9 | 30.0 | 8280 | 192 | 1400 | 466 |
| WorldWallSeg | 60.0 x 22.0 x 9.0 | 11.0 | 3070 | - | 600 | - |
| WorldWallTower | 16.0 x 34.0 x 16.0 | 17.0 | 2824 | 56 | 700 | 233 |
| WorldCommunalHouse | 60.0 x 34.0 x 34.0 | 17.0 | 5616 | 58 | 800 | 266 |
| WorldTemple | 50.0 x 46.0 x 50.0 | 23.0 | 7502 | 238 | 1000 | 333 |
| WorldStoneBridge | 60.0 x 16.9 x 14.0 | 8.4 | 2612 | 48 | 700 | 233 |
| WorldStiltHouse | 24.0 x 20.0 x 18.0 | 10.0 | 1662 | - | 450 | - |
| WorldChamTower | 20.0 x 58.0 x 20.0 | 29.0 | 5236 | 116 | 1000 | 333 |
| WorldChamGreat | 43.6 x 112.0 x 52.8 | 56.0 | 19190 | 497 | 1500 | 500 |
| WorldLighthouse | 34.7 x 140.0 x 45.9 | 70.0 | 13228 | 498 | 1500 | 500 |
| WorldDragonStatue | 24.0 x 60.0 x 24.0 | 30.0 | 4194 | 156 | 900 | 300 |
| WorldDrumMonument | 46.0 x 38.2 x 46.0 | 19.1 | 3746 | 262 | 800 | 266 |
| WorldWaterPavilion | 26.0 x 26.0 x 26.0 | 13.0 | 4000 | 90 | 700 | 233 |
| WorldStoneLantern | 5.4 x 9.0 x 5.4 | 4.5 | 474 | - | 260 | - |
| WorldPineTree | 24.0 x 31.7 x 23.7 | 14.6 | 792 | - | 450 | - |
| WorldGateRuin | 30.0 x 24.0 x 14.6 | 12.0 | 1890 | - | 450 | - |
| WorldCliffStairs | 27.5 x 20.0 x 40.0 | 10.0 | 3734 | - | 600 | - |

Mesh xa `<Tên>Far`: cùng cỡ bao, cùng dáng và màu, không có hộp va chạm riêng (dùng hộp của bản gần).

## Hộp va chạm đề xuất

### WorldPagodaTower
- (0.0, 3.5, 0.0) cỡ (43.0, 7.0, 43.0)
- (0.0, 31.0, 0.0) cỡ (25.0, 48.0, 25.0)
- (0.0, 78.0, 0.0) cỡ (17.0, 46.0, 17.0)
- (bậc bốn mặt: nêm dốc từ (0,0,27) lên (0,7,19), rộng 9)

### WorldGateGrand
- (-30.0, 17.5, 0.0) cỡ (30.0, 35.0, 22.0)
- (30.0, 17.5, 0.0) cỡ (30.0, 35.0, 22.0)
- (0.0, 32.0, 0.0) cỡ (30.4, 4.0, 22.0)
- (0.0, 36.0, 0.0) cỡ (92.0, 2.4, 24.0)
- (lối đi giữa x -15..15, y 0..30, xuyên suốt z: ĐỂ TRỐNG 30x30)

### WorldWallSeg
- (0.0, 9.9, 0.0) cỡ (60.0, 19.8, 9.0)
- (mặt đi trên tường y = 19,8, lan can ngoài (z+) cao thêm)

### WorldWallTower
- (0.0, 10.5, 0.0) cỡ (16.0, 21.0, 16.0)
- (0.0, 27.0, 0.0) cỡ (11.0, 12.0, 11.0)

### WorldCommunalHouse
- (0.0, 1.2, 0.0) cỡ (44.0, 2.4, 22.0)
- (0.0, 8.4, 0.0) cỡ (34.0, 12.0, 17.0)
- (0.0, 21.0, 0.0) cỡ (50.0, 13.0, 27.0)

### WorldTemple
- (0.0, 2.4, -5.7) cỡ (50.0, 4.8, 38.6)
- (0.0, 13.0, -8.0) cỡ (22.0, 17.0, 18.0)
- (0.0, 30.0, -8.0) cỡ (10.0, 24.0, 8.0)
- (bậc lên mặt tiền: nêm dốc từ (0,0,25) lên (0,4.8,14), rộng 12)

### WorldStoneBridge
- mặt cầu: sáu tấm dốc theo vòm, StructureKit.EXTRA dựng

### WorldStiltHouse
- (0.0, 5.8, 0.0) cỡ (24.0, 0.8, 14.0)
- (0.0, 12.6, -1.2) cỡ (19.0, 12.8, 13.0)

### WorldChamTower
- (0.0, 2.1, 0.0) cỡ (20.0, 4.2, 20.0)
- (0.0, 16.0, 0.0) cỡ (13.0, 24.0, 13.0)
- (0.0, 42.0, 0.0) cỡ (7.5, 28.0, 7.5)

### WorldChamGreat
- (0.0, 4.0, 0.0) cỡ (42.0, 8.0, 42.0)
- (0.0, 24.5, 0.0) cỡ (29.0, 33.0, 29.0)
- (0.0, 62.0, 0.0) cỡ (19.0, 44.0, 19.0)
- (0.0, 16.5, 17.5) cỡ (13.0, 24.0, 13.0)
- (bậc trước: nêm dốc từ (0,0,31) lên (0,8,22), rộng 8)

### WorldLighthouse
- (0.0, 4.7, 0.0) cỡ (31.0, 9.4, 31.0)
- (0.0, 57.0, 0.0) cỡ (18.0, 95.2, 18.0)
- (0.0, 118.0, 0.0) cỡ (19.0, 27.0, 19.0)

### WorldDragonStatue
- (0.0, 4.9, 0.0) cỡ (23.0, 9.8, 23.0)
- (0.0, 36.0, 1.0) cỡ (14.0, 52.0, 16.0)

### WorldDrumMonument
- (0.0, 3.0, 0.0) cỡ (46.0, 6.0, 46.0)
- (0.0, 22.0, 0.0) cỡ (40.0, 32.0, 40.0)

### WorldWaterPavilion
- (0.0, 1.1, 0.0) cỡ (26.0, 2.2, 26.0)
- (0.0, 12.0, 0.0) cỡ (20.0, 20.0, 20.0)

### WorldStoneLantern
- (0.0, 4.5, 0.0) cỡ (4.2, 9.0, 4.2)

### WorldPineTree
- (0.0, 12.0, 0.0) cỡ (2.4, 24.0, 2.4)

### WorldGateRuin
- (0.0, 1.8, 0.0) cỡ (30.0, 3.6, 8.0)
- (-10.5, 11.0, 0.0) cỡ (3.6, 20.0, 3.6)
- (10.5, 8.0, 0.0) cỡ (3.6, 14.0, 3.6)
- (-5.0, 17.8, 0.0) cỡ (13.4, 2.4, 3.2)

### WorldCliffStairs
- mặt dốc: hộp xoay quanh trục X góc 26,6 độ, tâm (0, 10, 0), cỡ (11,8 x 1 x 44,7), đầu thấp ở z = +20
- (-9.5, 8.0, 0.0) cỡ (5.0, 16.0, 40.0)
- (9.5, 8.0, 0.0) cỡ (5.0, 16.0, 40.0)

## Mesh cũ đã nâng cấp (giữ tên, hộp bao, gốc)

| Tên | Tam giác trước | sau | KB trước | sau | Cỡ bao |
|---|---|---|---|---|---|
| WorldGateTop | 5598 | 3252 | 237 | 96 | 73.2 x 39.9 x 22.6 |
| WorldJunk | 818 | 878 | 36 | 34 | 10.7 x 30.7 x 36.3 |
| WorldStele | 649 | 1254 | 45 | 42 | 11.1 x 16.7 x 16.2 |
| WorldStairDragon | 1586 | 1258 | 98 | 41 | 5.7 x 11.9 x 19.2 |
| WorldBrazier | 264 | 246 | 10 | 7 | 4.4 x 3.8 x 4.7 |
| WorldTreeA | 164 | 216 | 9 | 4 | 13.4 x 10.5 x 15.0 |
| WorldTreeB | 238 | 288 | 12 | 6 | 15.5 x 15.3 x 14.8 |
| WorldBanyan | 1676 | 1896 | 78 | 36 | 39.5 x 29.9 x 39.5 |
| WorldMother | 8874 | 10066 | 795 | 376 | 113.9 x 80.7 x 118.2 |
| WorldDrumStar | 192 | 2650 | 8 | 73 | 38.9 x 0.4 x 38.9 |
| WorldDrumLac | 364 | 684 | 14 | 22 | 30.6 x 0.2 x 23.5 |
| WorldDrumDeer | 336 | 590 | 12 | 18 | 37.2 x 0.2 x 25.5 |
| WorldDrumBoat | 702 | 727 | 26 | 22 | 37.5 x 0.2 x 21.6 |
| WorldDrumGeo | 153 | 618 | 6 | 21 | 29.9 x 0.8 x 30.8 |

## Mặt trống quảng trường

Giữ tên mesh, tâm, bán kính ngoài (60) và cách đặt của SceneList: sao 1 bản, Lạc 6, Hươu 6, Thuyền 8, Hình học 12. Có thể phóng 1,25 lần. Tổng tam giác khi ghép đủ: 23526 (hạn 24.000).

### Số cần đổi bên map (vòng 2, mặt trống phẳng hơn)

- `WorldLayout.Plaza.DrumStep = 0.1` (cũ 0.055), `DrumTop0 = -0.36` giữ nguyên, `DrumLift = 0` (mesh đã tự nâng 0,07 so với đĩa).
- `YardBuilder` đĩa `TamTrong`: mặt trên = `DrumTop0 + 10 * DrumStep` = 0.64 (cũ 0.3).
- `SceneList`: mọi mesh WorldDrumStar/Lac/Deer/Boat/Geo đặt ở `CFrame.new(0, 0, 0)` (bỏ các số 0.17, 0.05, -0.05, -0.17 và lift); chỉ xoay quanh trục Y như cũ.
- Gờ họa tiết nổi 0,10 đến 0,20 stud, mặt trên phẳng; ảnh Studio: anh\congtrinh\studio\.


Cao độ nền từng vành khớp các đĩa Part của YardBuilder (xem `TOPS` trong `art/world/drum.py`); nếu đổi cao độ đĩa thì sửa bảng đó rồi dựng lại.
