import sys,os,time,math,pickle
D=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[D,D+'/../lib']
import bpy, numpy as np, importlib
from mathutils import Vector
import boss_moc as M
t=time.time(); q=float(sys.argv[sys.argv.index('--')+1]); lv=sys.argv[sys.argv.index('--')+2]; out=sys.argv[sys.argv.index('--')+3]; views=sys.argv[sys.argv.index('--')+4].split(','); show=sys.argv[sys.argv.index('--')+5].split(',') if len(sys.argv)>sys.argv.index('--')+5 else ['mesh','limbs','crown','dark','eyes']
B=M.Boss(q); L=B.layers(lv); print({k:g.tri() for k,g in L.items()}, sum(g.tri() for g in L.values()), round(time.time()-t))
import render_boss as R, skin
T={}
if lv in('High','Medium'):
    for k,S in (dict(mesh=1024,limbs=1024,crown=1024) if lv=='High' else dict(mesh=512,limbs=512,crown=512)).items():
        if k in show: T[k]=skin.bake_skin(L[k],S,B.field); print(k,'nuong',round(time.time()-t))
R.scene2(); 
for k,g in L.items():
    if k in show: R.obj(k,g,neon=k in('eyes','cracks'),skin=T.get(k))
R.human((3,-30,0))
for v in views: R.view(v,os.path.join(out,v+'.png'))
print('xong',round(time.time()-t))
