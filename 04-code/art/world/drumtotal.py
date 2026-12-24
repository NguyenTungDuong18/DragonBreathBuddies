"""Tổng tam giác mặt trống khi ghép đủ như SceneList: sao 1 + Lạc 6 + Hươu 6 + Thuyền 8 + Hình học 12. python art/world/drumtotal.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bbox import info
n = {k: info('World' + k)[2] for k in ('DrumStar', 'DrumLac', 'DrumDeer', 'DrumBoat', 'DrumGeo')}
print(n, 'TỔNG', n['DrumStar'] + 6 * (n['DrumLac'] + n['DrumDeer']) + 8 * n['DrumBoat'] + 12 * n['DrumGeo'])
