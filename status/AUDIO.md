# AUDIO

## Đã xong
- **Nhạc** (tự viết, tự tổng hợp, không dùng mẫu âm hay bài dân ca có sẵn): Vịnh Rồng Hạ, Cưỡi mây, Quảng trường Trống Đồng, Động Ngọc. Mỗi bài 77-80 giây, lặp liền mạch. Cưỡi mây cùng nhịp và độ dài với Vịnh Rồng Hạ để chuyển qua lại khi bay nhanh.
- **53 tiếng động và khúc hiệu**, gộp sẵn trong `goi-tieng-dong.ogg`. Dương chỉ phải tải 5 file, xem `AUDIO-HUONG-DAN.md`.
- **Nghe thử:** `art/audio/out/nghe-thu-nhac.mp3` (3 phút 42), `nghe-thu-tieng-dong.mp3` (1 phút 46).
- **Code** `src/client/Audio/`: `AudioController` (nghe Remote và attribute), `Music` (đổi nhạc theo vùng, hạ nhạc lúc cao trào), `SoundPool` (giới hạn số tiếng, tiếng theo vị trí), `SoundBook` (độ to, tầm nghe), `AudioIds` (chỗ dán mã), `AudioPack` (máy sinh), `Fallback` (tiếng tạm).

## Kiểm tra
- `tools/lune run tests/audio.luau`: 27 bài đạt.
- `python3 art/audio/kiem_tra.py` (chạy trong `art/audio`): đo độ to, đỉnh, chỗ nối. Bốn bài nhạc -16,1 đến -17,1 LUFS, đỉnh thật không quá -1,7 dB, chỗ nối vòng không có gai. Ảnh phổ: `art/audio/kiem-tra/nhac-pho.png`.
- Làm lại từ đầu: `nhac_*.py`, `khuc_hieu.py`, `tieng_dong.py`, `dong_goi.py`, `nghe_thu.py`.

## Chưa chắc, cần tai người
- Máy làm việc không có loa: mọi thứ mới được kiểm bằng số đo và ảnh phổ, **chưa ai nghe**. Cần Dương nghe nhất: sáo có tự nhiên không, tiếng gầm có đủ oai không.
- Chưa chạy trong Studio. Cần thử nhất: vòng lặp cắt từ gói (`PlaybackRegion`, `LoopRegion`). Nếu hở tiếng thì tải riêng 6 file có chữ `Loop` cùng `FlightWind`.
- Tiếng tạm (khi chưa dán mã) dùng file có sẵn của Roblox. Độ chắc từng file ghi trong `Fallback.luau`; file thiếu thì im, có thể có một dòng báo trong Output. Nhạc tạm chỉ là tiếng chuông rất thưa.
- Hơi thở của mình kêu khi server xác nhận nên trễ bằng độ trễ mạng.

## REQUESTS
- RIDE: trong `playFx` của `DragonController`, gọi thêm `AudioController.cue(kind, cf)` (qua `AudioBridge`) để tiếng nhảy, đáp, gầm khớp đúng khung hình. Chưa gọi thì AUDIO tự đoán giờ theo màn lên rồng đầy đủ, màn ngắn sẽ lệch.
- CODE: thêm `AudioBridge.cue(kind, cf)` chuyển tiếp sang `controller.cue`. Bấm bỏ qua cảnh nở trứng thì tiếng vẫn kêu nốt tới giây thứ 5.
- CODE, `tests/sim.luau`: chế độ `real` đang báo 3 lỗi vì Roblox giả chưa có hàm của Sound. Thêm một vòng sau dòng `method("ParticleEmitter", "Emit", ...)`:
  `for _, name in { "Play", "Stop", "Pause" } do method("Sound", name, function() end) end`
  Đã thử trên bản chép tạm: 104 đạt, 0 lỗi, không còn cảnh báo âm thanh.
- LEAD: chép `art/audio/out/` vào `07-am-thanh` trên máy Dương.

DONE
