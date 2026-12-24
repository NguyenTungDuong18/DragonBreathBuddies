local Layout = require("../src/client/Ui/Layout")
for _, s in { {667,375},{844,390},{1024,768},{1366,768},{1920,1080} } do
  for _, input in {"Touch","Keyboard"} do
    local items = Layout.compute({w=s[1],h=s[2],input=input})
    local bad = {}
    for i, a in Layout.CHECKED do for j = i+1, #Layout.CHECKED do
      local b = Layout.CHECKED[j]
      if Layout.overlap(items[a], items[b]) then table.insert(bad, a.."x"..b) end
    end end
    if input=="Touch" then for _, a in Layout.CHECKED do if a ~= "xp" and Layout.overlap(items[a], items.jump) then table.insert(bad, a.."xjump") end end end
    for _, n in {"fire","Skill1","Skill2","Fusion","Dash","ride","down","questNav","menuEgg"} do if items[n].w < 48 then table.insert(bad, n.."small") end end
    for k,v in items do if v.x < 0 or v.y < 0 or v.x+v.w > s[1]+0.5 or v.y+v.h > s[2]+0.5 then table.insert(bad, k.."off") end end
    print(s[1].."x"..s[2], input, table.concat(bad, ","))
  end
end
