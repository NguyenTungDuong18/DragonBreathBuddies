local lib = require("../../tests/ride_lib")
for _, k in {"Youth","Adult"} do
 local d = lib.dragon(k,"Fire")
 d.dragon:SetTarget(lib.CFrame.new()) 
 for _, st in {"Idle","Bow"} do d.dragon:SetState(st) for i=1,90 do d.advance(1/60) end
  print(k,d.real,st,"muzzle",d.dragon:GetAnchor("Muzzle").Position,"top",d.dragon:GetAnchor("HeadTop").Position,"seat",d.dragon:GetSeat().Position,"neck",d.dragon:GetAnchor("Neck").Position,select(2,d.dragon:GetSpine(.3))) end end
