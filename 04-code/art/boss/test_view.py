import sys,os,time,math,pickle
D=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[D,D+'/../lib']
import bpy, numpy as np, importlib
from mathutils import Vector
import boss_moc as M
t=time.time(); q=float(sys.argv[sys.argv.index('--')+1]); lv=sys.argv[sys.argv.index('--')+2]; out=sys.argv[sys.argv.index('--')+3]; views=sys.argv[sys.argv.index('--')+4].split(','); show=sys.argv[sys.argv.index('--')+5].split(',') if len(sys.argv)>sys.argv.index('--')+5 else ['mesh','limbs','crown','dark','eyes']
B=M.Boss(q); L=B.layers(lv); print({k:g.tri() for k,g in L.items()}, sum(g.tri() for g in L.values()), round(time.time()-t))
import render_boss as R
R.scene2(); 
for k,g in L.items():
    if k in show: R.obj(k,g,neon=k in('eyes','cracks'))
R.human((16,-20,0))
for v in views: R.view(v,os.path.join(out,v+'.png'))
print('xong',round(time.time()-t))
