# Đổi TGA sang PNG bằng Blender chạy ngầm:
#   blender.exe -b --python art/world/tools/tga2png.py -- <vào.tga> <ra.png>
import sys

import bpy

src, dst = sys.argv[-2:]
img = bpy.data.images.load(src)
img.file_format = "PNG"
img.save_render(dst)
print("đã ghi", dst)
