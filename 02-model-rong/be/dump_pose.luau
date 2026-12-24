-- Chạy DragonAnimator ngoài Roblox (bằng lune) rồi ghi tư thế xương ra JSON cho render_review.py
local fs=require("@lune/fs") local serde=require("@lune/serde") local roblox=require("@lune/roblox") local luau=require("@lune/luau") local process=require("@lune/process")
local R=process.cwd.."src/"

local src=fs.readFile(R.."client/DragonAnimator.luau")
local mock={GetService=function() return {WaitForChild=function() return {WaitForChild=function() return 1 end} end} end}
local rand={new=function() return {NextNumber=function(_,a,b) a=a or 0 b=b or 1 return a+(b-a)*0.5 end} end}
local mod=luau.load(luau.compile(src),{environment={game=mock,require=function() return {} end,CFrame=roblox.CFrame,Vector3=roblox.Vector3,Random=rand,Instance=roblox.Instance,warn=warn,print=print},injectGlobals=true,debugName="anim"})()
local el=process.args[1]
local data=luau.load(luau.compile(fs.readFile(R.."shared/MeshData/DragonBaby"..el..".luau")),{debugName="d"})()
local T=mod._test
local out={}
local shots=serde.decode("json",process.args[2]) -- [{state,time,speed?,turn?,phase?,blink?}]
for _,s in shots do
	local d=T.newState(el,data.bones)
	d.seed=3; d.phase=0; d.blinkIn=if s.blink then s.time-s.blink else 99
	d.state="Idle"; local cf=roblox.CFrame.new(); d.target=cf; T.advance(d,0.016)
	d.state=s.state; d.stateTime=0
	local n=math.floor(s.time*60)
	for i=1,n do
		if s.speed then cf=cf*roblox.CFrame.Angles(0,(s.turn or 0)/60,0)*roblox.CFrame.new(0,0,-s.speed/60) d.target=cf end
		if s.phase and i==n then d.phase=s.phase end
		T.advance(d,1/60)
	end
	local p={}
	for k,v in d.pose do p[k]={v:GetComponents()} end

	table.insert(out,p)
end
fs.writeFile(process.args[3],serde.encode("json",out))
