"""Ghi src/client/Audio/Library.luau và bảng 06-tai-lieu/NGUON-AM.md từ số đo do_tieng.tsv, chỉ gồm khóa mà Recipes.luau dùng.
Chạy: python art/audio/ghi_library.py (đứng ở 04-code). Thêm tiếng: thêm khóa vào tieng_that.txt, đo lại bằng do_tieng.luau, rồi chạy file này."""
import pathlib, re

ROOT = pathlib.Path(__file__).resolve().parents[2]
takes = {}
for line in (ROOT / "art/audio/do_tieng.tsv").read_text(encoding="utf8").splitlines():
    f = line.split("|")
    if len(f) == 14 and not line.startswith("#"):
        takes[f[0]] = dict(id=f[1], sec=float(f[2]), a=float(f[3]), b=float(f[4]), rms=float(f[6]), peak=float(f[7]),
                           bands=f[8:12], by=f[12], title=f[13].strip())

add, group, used, rows, names = re.compile(r'add\("(\w+)"'), "", {}, [], []
for line in (ROOT / "src/client/Audio/Recipes.luau").read_text(encoding="utf8").splitlines():
    if m := re.match(r'group = "(.+)"', line):
        group = m[1]
    if m := add.search(line):
        names.append(m[1])
        rows.append((group, m[1], []))
    for keys, opts in re.findall(r'layer\("([^"]+)"(?:, (\{.*?\}))?\)(?=[,)]|$)', line):
        rows[-1][2].append((keys, opts[1:-1].strip()))
        for key in keys.split():
            used.setdefault(key, []).append(names[-1])

missing = [k for k in used if k not in takes]
assert not missing, f"chưa đo: {missing}"

out = ["--!strict", "-- Library: các bản THU THẬT lấy từ Creator Store, chỉ của ProSoundEffects hoặc tài khoản Roblox (Roblox cấp phép, miễn phí). Dương đồng ý 25/12/2026.",
       "-- Do art/audio/ghi_library.py sinh ra từ số đo do_tieng.tsv, đừng sửa tay. Danh sách kèm chỗ dùng: 06-tai-lieu/NGUON-AM.md.",
       "-- from, to: khoảng nghe thấy trong file (bỏ khoảng lặng đầu để tiếng kêu ngay); loud: RMS cao nhất; peak: đỉnh sóng (Recipes cân độ to theo hai số này).",
       "export type Take = { id: string, title: string, seconds: number, from: number, to: number, loud: number, peak: number, by: \"ProSoundEffects\" | \"Roblox\" }", "",
       "local function take(id: string, title: string, seconds: number, from: number, to: number, loud: number, peak: number, by: \"Roblox\"?): Take",
       "\treturn { id = id, title = title, seconds = seconds, from = from, to = to, loud = loud, peak = peak, by = by or \"ProSoundEffects\" }", "end", "",
       "local Library: { [string]: Take } = {"]
for key in sorted(used, key=lambda k: (re.sub(r"\d+$", "", k), int(re.search(r"\d*$", k)[0] or 0))):
    t = takes[key]
    a, b = max(0, t["a"] - 0.005), min(t["sec"], t["b"] + 0.05)
    extra = ', "Roblox"' if t["by"] == "Roblox" else ""
    out.append(f'\t{key} = take("{t["id"]}", "{t["title"]}", {t["sec"]:.2f}, {a:.3f}, {b:.3f}, {t["rms"]}, {t["peak"]}{extra}),')
out += ["}", "", "return Library", ""]
(ROOT / "src/client/Audio/Library.luau").write_text("\n".join(out), encoding="utf8", newline="\n")

doc = ROOT.parent / "06-tai-lieu/NGUON-AM.md"
head, mark = "", "<!-- BẢNG TỰ SINH: art/audio/ghi_library.py -->"
if doc.exists():
    head = doc.read_text(encoding="utf8").split(mark)[0]
md = [head + mark, "", "## Công thức từng tiếng", "", "Mỗi lớp: bản thu (thay phiên) và cách xử lý. `at` trễ, `pitch` tốc độ, `eq` trầm/trung/cao dB, `cut` lấy ngần ấy giây, `fade` tắt dần.", "",
      "| Nhóm | Tiếng | Lớp | Bản thu | Xử lý |", "|---|---|---|---|---|"]
for g, name, layers in rows:
    for i, (keys, opts) in enumerate(layers, 1):
        md.append(f"| {g if i == 1 else ''} | {name if i == 1 else ''} | {i} | {keys.replace(' ', ', ')} | {opts} |")
mix = ROOT / "art/audio/do_tron.tsv"
if mix.exists():
    md += ["", "## Mức to đo trong Studio", "", "Đo cả tiếng đã chồng lớp, trước nén nhóm (`do_tron.luau`). RMS là khoảnh khắc to nhất; phổ như bảng dưới; Kêu sau là giây từ lúc phát tới lúc nghe thấy.", "",
           "| Nhóm | Tiếng | RMS mới | Đỉnh mới | Kêu sau | Phổ mới | RMS cũ | Đỉnh cũ | Phổ cũ |", "|---|---|---|---|---|---|---|---|---|"]
    for line in mix.read_text(encoding="utf8").splitlines():
        f = line.split("|")
        if f[1] in names:
            old = [f[8], f[9], f[11]] if len(f) > 11 else ["không có", "", ""]
            md.append(f"| {f[0]} | {f[1]} | {f[2]} | {f[4]} | {f[5]} | {f[6]} | {' | '.join(old)} |")
md += ["", "## Bản thu", "", "Đo trong Studio 25/12/2026: mọi mã dưới đây `IsReady`, độ dài lớn hơn 0. Phổ là phần trăm năng lượng dưới 200 Hz / 200-2000 / 2000-6000 / trên 6000.", "",
       "| Khóa | Mã | Tên trên Creator Store | Người đăng | Giây | RMS | Đỉnh | Phổ | Dùng ở |", "|---|---|---|---|---|---|---|---|---|"]
for key in sorted(used):
    t = takes[key]
    md.append(f"| {key} | {t['id']} | {t['title']} | {t['by']} | {t['sec']:.1f} | {t['rms']} | {t['peak']} | {'/'.join(t['bands'])} | {', '.join(dict.fromkeys(used[key]))} |")
doc.write_text("\n".join(md) + "\n", encoding="utf8", newline="\n")
print(len(names), "tieng,", len(used), "ban thu,", sum(len(r[2]) for r in rows), "lop")
