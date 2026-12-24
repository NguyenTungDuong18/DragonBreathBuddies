"""Xem nhanh khi làm: python3 look.py Fire side,front,q34,head [cỡ] [mẫu]  -> /tmp/yl_*.png"""
import sys, youth_blend as D, build_youth as B
CAMS = dict(side=((40, 1, 3.4), (0, .75, 3.1), 108), front=((0, -40, 4.2), (0, 0, 3.3), 165), q34=((19, -27, 9), (0, .6, 3.0), 98), back=((20, 27, 13), (0, 1, 2.8), 100), head=((9, -17, 6.6), (0, -2.7, 5.3), 125), headf=((0, -18, 5.4), (0, -3.2, 5.4), 140), top=((3, 2, 34), (0, 1, 2), 90), rear=((14, 10, 7), (0, 5, 3), 100), under=((14, -14, -4), (0, -1, 2), 80))
if __name__ == '__main__':
    a = sys.argv; w = int(a[3]) if len(a) > 3 else 800; D.scene((w, w*3//4), int(a[4]) if len(a) > 4 else 8); m = dict(body=D.mat('b'), outline=D.mat('o', True)); D.build(a[1], m)
    for v in a[2].split(','): D.aim(*CAMS[v]); D.shot(f'/tmp/yl_{a[1]}_{v}.png')
