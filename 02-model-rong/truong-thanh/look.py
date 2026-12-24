"""Xem nhanh khi làm: python3 look.py Fire side,front,q34,head [rộng] [mẫu]  -> /tmp/al_*.png"""
import sys, adult_blend as D, build_adult as B
CAMS = dict(side=((70, 6.2, 9), (0, 6.2, 6.6), 72), front=((0, -70, 10), (0, -4, 7.6), 128), q34=((42, -44, 17), (0, 4.6, 6.4), 72), back=((40, 48, 22), (0, 6, 5), 72), head=((14, -25, 13.6), (0, -5.2, 12.0), 118), hside=((36, -5.6, 12.6), (0, -5.0, 12.2), 118), hfront=((0, -46, 12.4), (0, -6, 12.0), 175), hlow=((16, -30, 7.0), (0, -5.6, 11.8), 125), saddle=((20, -14, 16), (0, -1, 5.6), 85), shoulder=((26, -14, 11), (0, -1.8, 4.6), 95), hip=((26, 14, 11), (0, 4.6, 4.6), 95), top=((8, 6, 70), (0, 6, 2), 72))
if __name__ == '__main__':
    a = sys.argv; w = int(a[3]) if len(a) > 3 else 640; D.scene((w, w*3//4), int(a[4]) if len(a) > 4 else 5); m = dict(body=D.mat('b'), outline=D.mat('o', True)); D.build(a[1], m)
    for v in a[2].split(','): D.aim(*CAMS[v]); D.shot(f'/tmp/al_{a[1]}_{v}.png')
