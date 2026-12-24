"""Xuất mesh Blender -> ModuleScript Luau (đọc bằng MeshLoader). 1 đơn vị Blender = 1 stud.
Blender: mặt trước nhìn về -Y, trên là +Z. Roblox: mặt trước -Z, trên +Y. Đổi trục: (-x, z, y).
export(objs, name, out_dir, armature=None, outline=0.0, outline_color=(r,g,b) sRGB 0..1)
 - objs: danh sách object mesh, được gộp làm 1 MeshPart. Modifier được áp dụng (trừ Armature).
 - màu: color attribute 'Col' (FLOAT_COLOR/BYTE_COLOR, CORNER hoặc POINT), giá trị trong Blender là linear;
   xuất ra sRGB. alpha giữ nguyên. Không có 'Col' thì trắng.
 - uv: uv layer đang active nếu có. Trọng số: vertex group trùng tên bone (tối đa 4).
"""
import bpy, base64, struct, os
import numpy as np
from mathutils import Matrix
C = Matrix(((-1,0,0,0),(0,0,1,0),(0,1,0,0),(0,0,0,1)))   # blender -> roblox
def _srgb(c):
    c=np.clip(c,0,1);return np.where(c<=0.0031308,c*12.92,1.055*np.power(c,1/2.4)-0.055)
def _b64(a):return base64.b64encode(a.tobytes()).decode()
def _collect(objs,armature,bone_idx):
    P=[];N=[];K=[];U=[];W=[];B=[];T=[];off=0;hasuv=False
    dg=bpy.context.evaluated_depsgraph_get()
    for o in objs:
        saved=[(m,m.show_viewport) for m in o.modifiers if m.type=='ARMATURE']
        for m,_ in saved:m.show_viewport=False
        dg.update();ev=o.evaluated_get(dg);me=ev.to_mesh();me.calc_loop_triangles()
        nl=len(me.loops);M=np.array(C@o.matrix_world);NM=np.linalg.inv(M[:3,:3]).T
        co=np.empty(len(me.vertices)*3,np.float32);me.vertices.foreach_get('co',co);co=co.reshape(-1,3)@M[:3,:3].T+M[:3,3]
        lv=np.empty(nl,np.int32);me.loops.foreach_get('vertex_index',lv)
        nn=np.empty(nl*3,np.float32);me.corner_normals.foreach_get('vector',nn);nn=nn.reshape(-1,3)@NM.T
        nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-9)
        col=np.ones((nl,4),np.float32);ca=me.color_attributes.get('Col')
        if ca:
            a=np.empty(len(ca.data)*4,np.float32);ca.data.foreach_get('color',a);a=a.reshape(-1,4)
            col=a if ca.domain=='CORNER' else a[lv]
        col=col.copy();col[:,:3]=_srgb(col[:,:3])
        uv=np.zeros((nl,2),np.float32)
        if me.uv_layers.active:
            hasuv=True;a=np.empty(nl*2,np.float32);me.uv_layers.active.data.foreach_get('uv',a);uv=a.reshape(-1,2).copy();uv[:,1]=1-uv[:,1]
        names=[g.name for g in o.vertex_groups]
        vb=np.zeros((len(me.vertices),4),np.uint8);vw=np.zeros((len(me.vertices),4),np.float32)
        if bone_idx:
            for v in me.vertices:
                g=sorted([(x.weight,bone_idx[names[x.group]]) for x in v.groups if x.weight>1e-4 and names[x.group] in bone_idx],reverse=True)[:4]
                s=sum(x[0] for x in g)
                if s<=0:raise ValueError(f'{o.name}: đỉnh {v.index} không có trọng số xương')
                for i,(w,b) in enumerate(g):vb[v.index,i]=b;vw[v.index,i]=w/s
        tl=np.empty(len(me.loop_triangles)*3,np.int32);me.loop_triangles.foreach_get('loops',tl)
        P.append(co[lv]);N.append(nn);K.append(col);U.append(uv);B.append(vb[lv]);W.append(vw[lv]);T.append(tl+off);off+=nl
        ev.to_mesh_clear()
        for m,s in saved:m.show_viewport=s
    c=lambda x:np.concatenate(x)
    return c(P),c(N),c(K),c(U),c(B),c(W),c(T),hasuv
def _pack(P,N,K,U,B,W,T,hasuv,skinned):
    scale=float(np.abs(P).max())/32767 or 1e-6
    q=np.round(P/scale).astype(np.int16);n=np.round(N*127).astype(np.int8);k=np.round(np.clip(K,0,1)*255).astype(np.uint8)
    w=np.round(W*255).astype(np.uint8);u=U.astype(np.float32)
    rows=np.concatenate([q.view(np.uint8).reshape(len(q),-1),n.view(np.uint8),k,u.view(np.uint8).reshape(len(u),-1),B,w],axis=1)
    _,first,inv=np.unique(rows,axis=0,return_index=True,return_inverse=True);inv=inv.reshape(-1)
    tri=inv[T].reshape(-1,3);tri=tri[(tri[:,0]!=tri[:,1])&(tri[:,1]!=tri[:,2])&(tri[:,0]!=tri[:,2])]
    assert len(first)<=60000 and len(tri)<=20000,(len(first),len(tri))
    d=[f'scale={scale!r}',f'vertices={len(first)}',f'triangles={len(tri)}',f'pos="{_b64(q[first])}"',f'nrm="{_b64(n[first])}"',f'col="{_b64(k[first])}"',f'tri="{_b64(tri.astype(np.uint16))}"']
    if hasuv:d.append(f'uv="{_b64(u[first])}"')
    if skinned:d+= [f'bi="{_b64(B[first])}"',f'bw="{_b64(w[first])}"']
    return '{'+','.join(d)+'}',len(first),len(tri)
def export(objs,name,out_dir,armature=None,outline=0.0,outline_color=(.16,.07,.09)):
    bones=[];idx={}
    if armature:
        order=[];
        def walk(b):
            order.append(b)
            for c in b.children:walk(c)
        for b in armature.data.bones:
            if not b.parent:walk(b)
        for i,b in enumerate(order):
            idx[b.name]=i;h=C@armature.matrix_world@b.head_local
            # xương trong Roblox: trục song song thế giới, gốc tại head -> dễ xoay bằng code
            bones.append(f'{{name="{b.name}",parent={idx[b.parent.name]+1 if b.parent else 0},pos={{{h.x:.5f},{h.y:.5f},{h.z:.5f}}}}}')
    r=_collect(objs,armature,idx);body,nv,nt=_pack(*r,bool(armature));parts=[f'mesh={body}'];info=(nv,nt)
    if outline>0:
        P,N,K,U,B,W,T,_=r;key=np.round(P,4);_,inv=np.unique(key,axis=0,return_inverse=True);inv=inv.reshape(-1)
        S=np.zeros((inv.max()+1,3));np.add.at(S,inv,N);S/=np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9);sn=S[inv].astype(np.float32)
        K2=np.ones_like(K);K2[:,:3]=outline_color;T2=T.reshape(-1,3)[:,::-1].reshape(-1)
        b2,_,_=_pack((P+sn*outline).astype(np.float32),-sn,K2,U*0,B,W,T2,False,bool(armature));parts.append(f'outline={b2}')
    if bones:parts.append('bones={'+','.join(bones)+'}')
    os.makedirs(out_dir,exist_ok=True);p=os.path.join(out_dir,name+'.luau')
    open(p,'w').write('-- Tự sinh bởi art/lib/meshpack.py, đừng sửa tay\nreturn {'+',\n'.join(parts)+'}\n')
    print('meshpack',name,'verts',info[0],'tris',info[1],'KB',os.path.getsize(p)//1024);return p
