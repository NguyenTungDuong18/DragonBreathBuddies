local fs=require("@lune/fs") local scene=require("./scene")()
local V=require("@lune/roblox").Vector3
local at={} for i,v in require("@lune/process").args do at[i]=tonumber(v) end if #at<3 then at={0,10,30} end -- mat dung
local s=scene.require(scene.client.World.Scenery) s.build("High")
local t={} for _,p in s.all() do if (p.item.lo or 1)>1 then continue end local n=p.item.mesh local e=t[n] or {n=n,c=0,near=0,tr=tonumber(fs.readFile("src/shared/MeshData/"..n..".luau"):match("triangles=(%d+)"))} t[n]=e e.c+=1 local d=(p.cf.Position-V.new(table.unpack(at))).Magnitude if d<p.range and d>=p.minRange then e.near+=1 end end
local l={} for _,e in t do table.insert(l,e) end table.sort(l,function(a,b) return a.near*a.tr>b.near*b.tr end)
for i=1,22 do local e=l[i] print(e.n,e.near.."/"..e.c,e.tr,e.near*e.tr) end
