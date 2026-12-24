local fs=require("@lune/fs") local scene=require("./scene")()
local V=require("@lune/roblox").Vector3
local W=scene.server.World scene.require(W.WorldBuilder).build(scene.require(W.YardBuilder).build())
local s=scene.require(scene.client.World.Scenery) s.build("High")
local t={} for _,p in s.all() do local n=p.item.mesh local e=t[n] or {n=n,c=0,near=0,tr=tonumber(fs.readFile("src/shared/MeshData/"..n..".luau"):match("triangles=(%d+)"))*(if p.rim then 2 else 1)} t[n]=e e.c+=1 if (p.cf.Position-V.new(0,10,30)).Magnitude<p.range then e.near+=1 end end
local l={} for _,e in t do table.insert(l,e) end table.sort(l,function(a,b) return a.near*a.tr>b.near*b.tr end)
for i=1,16 do local e=l[i] print(e.n,e.near.."/"..e.c,e.tr,e.near*e.tr) end
