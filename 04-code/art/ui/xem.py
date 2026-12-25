"""Ve cay giao dien (JSON cua xem.luau) thanh anh duyet, khong can Studio. Can Pillow, numpy, phong chu cua Roblox tren may.
  python art/ui/xem.py <thu-muc-json> <anh-nen.jpg> <thu-muc-anh>
Gan dung Roblox: UIScale, UICorner, UIStroke, UIGradient, UIListLayout, UIGridLayout, UIPadding, chu co vien. Khong co: ViewportFrame.
"""
import sys, os, json, glob, re, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = max(glob.glob(r"C:\Program Files\Roblox\Versions\*\content\fonts\BuilderSans-Bold.otf"), key=os.path.getmtime)
BAND = 58


def font(family, size, cache={}):
    name = "Oswald-Bold.ttf" if "Oswald" in family else "BuilderSans-Bold.otf"
    key = (name, size)
    if key not in cache:
        path = os.path.join(os.path.dirname(FONTS), name)
        probe = ImageFont.truetype(path, 1000)
        cache[key] = ImageFont.truetype(path, max(6, size * 1000 / sum(probe.getmetrics())))  # TextSize la chieu cao dong
    return cache[key]


def atlas():
    text = open(os.path.join(HERE, "../../src/client/Ui/IconData.luau"), encoding="utf8").read()
    faces = re.findall(r"\t\[\[\n(.*?)\]\],", text[:text.index("local ICONS")], re.S)
    icons = {n: (c, p) for n, c, p in re.findall(r'\t(\w+) = \{\n\t\tcolors = "([^"]*)",\n\t\tpixels = \[\[\n(.*?)\]\]', text, re.S)}
    icons |= {n: (c, faces[int(i) - 1]) for n, c, i in re.findall(r'\t(\w+) = \{ colors = "([^"]*)", pixels = FACE\[(\d)\]', text)}
    rows = -(-len(icons) // 10)
    a = np.zeros((rows * 32 + 128, 320, 4))
    for i, n in enumerate(sorted(icons)):
        cols = [[int(c[k:k + 2], 16) for k in (0, 2, 4)] + [255] for c in icons[n][0].split()]
        for y, line in enumerate(icons[n][1].split("\n")):
            for x, ch in enumerate(line):
                if ch != ".":
                    a[i // 10 * 32 + y, i % 10 * 32 + x] = cols[int(ch, 16) - 1]
    q = np.array([[int(ch, 16) * 17 for ch in line] for line in re.search(r"DRUM = \[\[\n(.*?)\]\]", text, re.S).group(1).split("\n")])
    q = np.concatenate([q[:, ::-1], q], 1)
    a[rows * 32:, :128, :3] = 255
    a[rows * 32:, :128, 3] = np.concatenate([q[::-1], q])
    return a / 255


ATLAS = atlas()


def ramp(keys, t):
    keys = np.array(keys, float)
    return np.stack([np.interp(t, keys[:, 0], keys[:, i]) for i in range(1, keys.shape[1])], -1)


class View:
    def __init__(s, w, h, back):
        s.w, s.h = w, h + BAND
        im = Image.open(back).convert("RGB")
        k = max(s.w / im.width, s.h / im.height)
        im = im.resize((math.ceil(im.width * k), math.ceil(im.height * k)), 1)
        s.px = np.asarray(im.crop((0, 0, s.w, s.h)), float) / 255

    def blend(s, x0, y0, color, alpha, clip):
        """color, alpha la mang o vi tri nguyen (x0, y0)"""
        H, W = alpha.shape
        cx0, cy0, cx1, cy1 = max(x0, clip[0], 0), max(y0, clip[1], 0), min(x0 + W, clip[2], s.w), min(y0 + H, clip[3], s.h)
        if cx1 <= cx0 or cy1 <= cy0:
            return
        sl = np.s_[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0]
        a = np.clip(alpha[sl], 0, 1)[..., None]
        c = color[sl] if np.ndim(color) == 3 else np.asarray(color)
        d = s.px[cy0:cy1, cx0:cx1]
        d[:] = d * (1 - a) + c * a

    def grid(s, box, pad, rot):
        x, y, w, h = box
        r = math.hypot(w, h) / 2 if rot else 0
        cx, cy = x + w / 2, y + h / 2
        hx, hy = (r, r) if rot else (w / 2, h / 2)
        x0, y0, x1, y1 = (int(math.floor(cx - hx - pad)), int(math.floor(cy - hy - pad)), int(math.ceil(cx + hx + pad)), int(math.ceil(cy + hy + pad)))
        x0, y0, x1, y1 = max(x0, -8), max(y0, -8), min(x1, s.w + 8), min(y1, s.h + 8)
        if x1 <= x0 or y1 <= y0:
            return None
        Y, X = np.mgrid[y0:y1, x0:x1] + 0.5
        X, Y = X - cx, Y - cy
        if rot:
            c, n = math.cos(math.radians(-rot)), math.sin(math.radians(-rot))
            X, Y = X * c - Y * n, X * n + Y * c
        return x0, y0, X, Y

    def shape(s, box, radius, color, alpha, clip, rot=0, grad=None, stroke=0):
        g = s.grid(box, stroke + 1, rot)
        if not g:
            return
        x0, y0, X, Y = g
        w, h = box[2], box[3]
        radius = min(radius, w / 2, h / 2)
        qx, qy = np.abs(X) - w / 2 + radius, np.abs(Y) - h / 2 + radius
        d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - radius
        m = np.clip(0.5 - d, 0, 1) if not stroke else np.clip(stroke / 2 + 0.5 - np.abs(d - stroke / 2), 0, 1)
        col, al = tint(grad, X, Y, w, h, color, alpha)
        s.blend(x0, y0, col, m * al, clip)


def tint(grad, X, Y, w, h, color, alpha):
    if not grad:
        return np.array(color), alpha
    a = math.radians(grad.get("Rotation", 0))
    L = abs(w * math.cos(a)) + abs(h * math.sin(a)) or 1
    t = 0.5 + (X * math.cos(a) + Y * math.sin(a)) / L
    return np.array(color) * ramp(grad["Color"], t), alpha * (1 - ramp(grad["Transparency"], t)[..., 0])


def kid(node, cls):
    return next((k for k in node["kids"] if k["class"] == cls), None)


def wrap(text, f, width, on):
    lines = []
    for part in text.split("\n"):
        line = ""
        for word in part.split(" "):
            new = (line + " " + word) if line else word
            if on and line and f.getlength(new) > width:
                lines.append(line)
                line = word
            else:
                line = new
        lines.append(line)
    return lines


def text_width(node):
    return font(node["Font"], node["TextSize"]).getlength(node["Text"])


def draw_text(v, node, box, scale, clip):
    text = re.sub("<[^>]*>", "", node["Text"])
    x, y, w, h = box
    if not text or w < 1 or h < 1:
        return
    f, S = font(node["Font"], node["TextSize"] * scale), 1
    lines = wrap(text, f, w + 1, node["TextWrapped"])
    if node["TextTruncate"] == "AtEnd" and f.getlength(lines[0]) > w:
        while lines[0] and f.getlength(lines[0] + "...") > w:
            lines[0] = lines[0][:-1]
        lines[0] += "..."
    step = node["TextSize"] * scale
    total = step * len(lines)
    ty = {"Top": y, "Bottom": y + h - total}.get(node["TextYAlignment"], y + (h - total) / 2)
    strokes = [k for k in node["kids"] if k["class"] == "UIStroke" and k["ApplyStrokeMode"] == "Contextual"]
    grad = kid(node, "UIGradient")
    over = max(f.getlength(l) for l in lines) > w + 1 or total > h + 2
    if over:
        v.over.append(f"{node['name']}: '{text[:40]}' rong {max(f.getlength(l) for l in lines):.0f}/{w:.0f} cao {total:.0f}/{h:.0f}")
    for i, line in enumerate(lines):
        lw = f.getlength(line)
        tx = {"Left": x, "Right": x + w - lw}.get(node["TextXAlignment"], x + (w - lw) / 2)
        for st in strokes + [None]:
            t = st["Thickness"] * scale if st else 0
            pad = int(t + 4)
            im = Image.new("L", (int(lw) + 2 * pad + 2, int(step * 1.3) + 2 * pad))
            fx, fy = tx - math.floor(tx), (ty + i * step) - math.floor(ty + i * step)
            ImageDraw.Draw(im).text((pad + fx, pad + fy), line, 255, f, stroke_width=round(t) if t else 0)
            a = np.asarray(im, float) / 255 * (1 - node["TextTransparency"]) * (1 - (st["Transparency"] if st else 0))
            x0, y0 = math.floor(tx) - pad, math.floor(ty + i * step) - pad
            color = st["Color"] if st else node["TextColor3"]
            if grad and not st:
                Y, X = np.mgrid[0:a.shape[0], 0:a.shape[1]] + 0.5
                color, a = tint(grad, X + x0 - x - w / 2, Y + y0 - y - h / 2, w, h, color, a)
            v.blend(x0, y0, np.array(color), a, clip)


def draw(v, node, parent, scale, clip, at=None):
    own = kid(node, "UIScale")
    scale = scale * (own["Scale"] if own else 1)
    k = own["Scale"] if own else 1
    px, py, pw, ph = parent
    sx, ox, sy, oy = at[1] if at and at[1] else node["Size"]
    bw, bh = {"RelativeXX": (pw, pw), "RelativeYY": (ph, ph)}.get(node["SizeConstraint"], (pw, ph))
    w, h = sx * bw * k + ox * scale, sy * bh * k + oy * scale
    pad = kid(node, "UIPadding")
    if node["AutomaticSize"] == "X":
        inner = [text_width(node)] if "Text" in node else [text_width(c) for c in node["kids"] if "Text" in c]
        w = max(w, (max(inner or [0]) + (pad["PaddingLeft"][1] + pad["PaddingRight"][1] if pad else 0)) * scale)
    if at:
        x, y = at[0]
    else:
        p, a = node["Position"], node["AnchorPoint"]
        ps = scale / k
        x, y = px + p[0] * pw + p[1] * ps - a[0] * w, py + p[2] * ph + p[3] * ps - a[1] * h
    box, rot = (x, y, w, h), node["Rotation"]
    corner = kid(node, "UICorner")
    radius = corner["CornerRadius"][0] * min(w, h) + corner["CornerRadius"][1] * scale if corner else 0
    grad = kid(node, "UIGradient")
    if node["BackgroundTransparency"] < 1:
        v.shape(box, radius, node["BackgroundColor3"], 1 - node["BackgroundTransparency"], clip, rot, grad)
    if "ImageRectOffset" in node and node["ImageRectSize"][0]:
        g = v.grid(box, 0, rot)
        if g:
            x0, y0, X, Y = g
            cell = node["ImageRectSize"][0]
            iw, ih = (min(w, h),) * 2 if node["ScaleType"] == "Fit" else (w, h)
            u, t = (X / iw + 0.5) * cell, (Y / ih + 0.5) * cell
            inside = (u >= 0) & (t >= 0) & (u < cell) & (t < cell)
            oxy = node["ImageRectOffset"]
            if cell == 32:
                c = ATLAS[np.clip(t, 0, cell - 1).astype(int) + int(oxy[1]), np.clip(u, 0, cell - 1).astype(int) + int(oxy[0])]
            else:  # mat trong: noi suy
                u, t = np.clip(u - 0.5, 0, cell - 1.001), np.clip(t - 0.5, 0, cell - 1.001)
                i, j = u.astype(int) + int(oxy[0]), t.astype(int) + int(oxy[1])
                fu, ft = (u % 1)[..., None], (t % 1)[..., None]
                c = (ATLAS[j, i] * (1 - fu) + ATLAS[j, i + 1] * fu) * (1 - ft) + (ATLAS[j + 1, i] * (1 - fu) + ATLAS[j + 1, i + 1] * fu) * ft
            m = inside * 1.0
            if radius:
                r = min(radius, w / 2, h / 2)
                qx, qy = np.abs(X) - w / 2 + r, np.abs(Y) - h / 2 + r
                m = m * np.clip(0.5 - (np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r), 0, 1)
            v.blend(x0, y0, c[..., :3] * np.array(node["ImageColor3"]), c[..., 3] * m * (1 - node["ImageTransparency"]), clip)
    for st in node["kids"]:
        if st["class"] == "UIStroke" and st["ApplyStrokeMode"] == "Border":
            v.shape(box, radius, st["Color"], 1 - st["Transparency"], clip, rot, kid(st, "UIGradient"), st["Thickness"] * scale)
    if "Text" in node:
        draw_text(v, node, box, scale, clip)
    if node["ClipsDescendants"] or node["class"] == "ScrollingFrame":
        clip = (max(clip[0], round(x)), max(clip[1], round(y)), min(clip[2], round(x + w)), min(clip[3], round(y + h)))
    if pad:
        l, r, t, b = ((pad[f"Padding{s}"][0] * (w if s in ("Left", "Right") else h) + pad[f"Padding{s}"][1] * scale) for s in ("Left", "Right", "Top", "Bottom"))
        x, y, w, h = x + l, y + t, w - l - r, h - t - b
    kids = [c for c in node["kids"] if "Size" in c]
    lst, grd = kid(node, "UIListLayout"), kid(node, "UIGridLayout")
    spots = {}
    if lst or grd:
        order = sorted(kids, key=lambda c: c["LayoutOrder"])
        if grd:
            cw, ch = grd["CellSize"][1] * scale, grd["CellSize"][3] * scale
            gx, gy = grd["CellPadding"][1] * scale, grd["CellPadding"][3] * scale
            cols = max(1, int((w + gx) // (cw + gx)))
            for i, c in enumerate(order):
                spots[id(c)] = ((x + i % cols * (cw + gx), y + i // cols * (ch + gy)), grd["CellSize"])
        else:
            horizontal, gap = lst["FillDirection"] == "Horizontal", lst["Padding"][1] * scale
            size = [(c["Size"][0] * w + c["Size"][1] * scale, c["Size"][2] * h + c["Size"][3] * scale) for c in order]
            full = sum(q[0 if horizontal else 1] for q in size) + gap * (len(order) - 1)
            pos = (x + w - full if lst["HorizontalAlignment"] == "Right" else x) if horizontal else y
            for c, q in zip(order, size):
                spots[id(c)] = ((pos, y) if horizontal else (x, pos), None)
                pos += q[0 if horizontal else 1] + gap
    for c in sorted(kids, key=lambda c: c["ZIndex"]):
        draw(v, c, (x, y, w, h), scale, clip, spots.get(id(c)))


def main():
    src, back, dst = sys.argv[1:4]
    os.makedirs(dst, exist_ok=True)
    only = sys.argv[4:]
    for path in sorted(glob.glob(src + "/*.json")):
        name = os.path.basename(path)[:-5]
        if only and name not in only:
            continue
        data = json.load(open(path, encoding="utf8"))
        v = View(data["w"], data["h"], back)
        v.over = []
        full = (0, 0, v.w, v.h)
        for c in sorted((c for c in data["root"]["kids"] if "Size" in c), key=lambda c: c["ZIndex"]):
            draw(v, c, (0, BAND, data["w"], data["h"]), 1, full)
        Image.fromarray((np.clip(v.px, 0, 1) * 255).astype(np.uint8)).save(f"{dst}/{name}.png")
        for line in v.over:
            print(name, "| CHU TRAN", line)


main()
