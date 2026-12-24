# Dragon Breath Buddies — quy ước chung Mốc 1
Workspace: /home/claude/dbb. Machine: 2 CPU cores, no GPU, shared by three teams: keep test renders small, one render at a time.
Python 3.13 with `bpy` 5.3.1 (import bpy headless; Cycles CPU works), numpy; pip/npm/GitHub reachable, other websites not from the shell.
Check code: `./check.sh` (rojo build + luau-lsp types; must be free of errors in your files). `tools/lune` runs pure-logic tests. Roblox engine itself is NOT available here: read the API in tools/globalTypes.d.luau, never invent members.
NEVER touch the user's computer (no mcp__remote-devices__* tools), never publish artifacts, never spawn other agents. Only the lead does that. Edit only your own files.

Game: Roblox, kids 7-12, Vietnamese-folklore world (Hạ Long mother-dragon legend, trống đồng motifs), anime look: flat 3-tone colours, bold dark outline, chunky shapes. Phones with 6 GB RAM, 16 players.
No uploaded assets exist (asset ids = none). Meshes are embedded as Luau data and built at runtime with EditableMesh (src/shared/MeshLoader.luau, art/lib/meshpack.py). Textures: either vertex colours, or EditableImage drawn/written at runtime (only usable as MeshPart.TextureContent / Decal content / ImageLabel.ImageContent, NOT for ParticleEmitter/Beam/Trail, which take only ids). Built-in particle textures that ship with the client may be used: rbxasset://textures/particles/{sparkles_main.dds,smoke_main.dds,fire_main.dds,explosion01_implosion_main.dds,explosion01_shockwave_main.dds,explosion01_core_main.dds,explosion01_smoke_main.dds}.
Units: 1 Blender unit = 1 stud; Blender forward -Y, up +Z -> Roblox forward -Z, up +Y (meshpack converts). Character is ~5 studs tall.

## Files and owners
- art/lib/meshpack.py, src/shared/MeshLoader.luau, default.project.json, check.sh: LEAD
- art/dragon/**, src/shared/MeshData/Dragon*.luau, src/client/DragonAnimator.luau: DRAGON team
- art/vfx/**, src/shared/MeshData/Vfx*.luau, src/client/Vfx/**: VFX team
- src/shared/{FusionRules,Config,Types}.luau, src/server/**, src/client/*.client.luau and other src/client/*.luau: CODE team
Client folder path at runtime: StarterPlayerScripts.DBB (children: Vfx folder, DragonAnimator, ...). Shared: ReplicatedStorage.DBB (MeshData folder, MeshLoader...).

## Interfaces (exact)
DragonAnimator (client ModuleScript):
  DragonAnimator.new(element: "Fire"|"Wind", parent: Instance, quality: "High"|"Medium"|"Light") -> Dragon   -- yields while building
  dragon:SetTarget(cf: CFrame)      -- desired ground pose of the dragon (feet), called every frame or less; animator smooths
  dragon:SetState(state: "Idle"|"Run"|"Breath"|"Happy"|"Sleep")
  dragon:GetMouth(): CFrame         -- world CFrame at the mouth, LookVector = breath direction
  dragon:Update(dt: number)         -- called from one RenderStepped by CODE team
  dragon:Destroy()
Vfx/Breath (client ModuleScript):
  Breath.start(element, getMouth: () -> CFrame, getTarget: () -> Vector3, quality, reduced: boolean) -> { Stop: (self) -> () }
Vfx/FireTornado:
  FireTornado.play(position: Vector3, opts: { quality: string, reduced: boolean, from: {Vector3}? }) -> ()   -- non-blocking; 4 s total; from = the two mouths, fire first then wind
Vfx/Common (VFX team may add anything here): camera shake honours reduced=true (none).
Elements: "Fire","Ice","Storm","Wind". Quality is a Player attribute "VfxQuality"; reduced effects is Player attribute "ReducedEffects".
Palette (sRGB): Fire core #FFF1B8, light #FFC23D, mid #FF7A2F, dark #D93A2B, ink #4A1420. Wind core #F4FFFB, light #A9F5DC, mid #4FD8B8, dark #1E9C94, ink #0F3D46.

## Verified in Roblox Studio by the lead (23:44)
- MeshLoader works: vertex colours, inverted-hull outline and bone skinning all render. Building ~1000 tris takes ~2 ms.
- MeshLoader.create now creates the Bone instances itself (correct bind pose). Just set bone.Transform (axis-aligned to mesh, rotation about the bone head). The outline part has its own identical bones: drive both.
- MeshPart origin is the bounding-box centre; MeshLoader sets PivotOffset so part:PivotTo(cf) puts the Blender origin at cf. Attribute "Center" holds the centre (needed if you scale Size: scale offset too).
- Decal.TextureContent / ColorMapContent = Content.fromObject(EditableImage) works. rbxasset particle textures listed above load.

# MILESTONE 2 (owner approved milestone 1: "dragons are beautiful, effects too, but the effects still look stiff and frozen")
Known facts from Studio: client EditableMesh budget is small, so MeshLoader builds one mesh at a time and freezes it with CreateDataModelContentAsync; always go through MeshLoader.create. Neon blows out vertex colours (Common.NEON_DIM = 0.6 fixes it). Skinned meshes work on runtime meshes, including outlines. Player zoomed in close with a tornado between camera and character: LEAD handles in CinemaCamera.
CinemaCamera.luau is LEAD's.

## Owners
- VFX team: src/client/Vfx/**, art/vfx/**, MeshData/Vfx*
- BABY team: art/dragon/** , MeshData/DragonBaby*.luau, src/client/DragonAnimator.luau (babies of all four elements: "Fire","Wind","Ice","Storm")
- YOUTH team: art/youth/**, MeshData/DragonYouth*.luau, src/client/YouthAnimator.luau. May import art/dragon/dragon_core.py and dragon_blend.py read-only (copy what must change).
- CODE team: everything else in src/, tests/**

## Interfaces
DragonAnimator.new(element, parent, quality) unchanged (baby), now for four elements.
YouthAnimator.new(element: "Fire"|"Wind"|"Ice"|"Storm", parent, quality) -> Dragon with everything DragonAnimator's Dragon has (SetTarget, SetState, GetMouth, Update, Destroy) plus
  states "Fly" | "FlyFast" | "Hover" in addition to Idle, Run, Breath, Happy, Sleep
  dragon:SetFlight(velocity: Vector3, turn: number)   -- world velocity; turn -1..1 (banking); drives the serpentine wave speed, lean, stretch
  dragon:SetBreathing(on: boolean)                     -- head and jaw breathe while flying or running, layered on the body state
  dragon:GetSeat(): CFrame                             -- world CFrame for the rider's HumanoidRootPart when sitting, facing forward
  dragon:SetTarget(cf) while flying means the body centre pose in the air; animator must not lag more than 1 stud when ridden:
  dragon:SetRidden(on: boolean)                        -- true: the root follows the target exactly, only the body, tail, mane lag
Sizes: baby about 3 studs tall; youth body about 11-12 studs long, back about 3.2 studs high, comfortable for a 5-stud character sitting behind the neck.
Flight numbers (catalog): walk 16, ride-run 28, fly 45 studs/s, ceiling 250 studs, camera bank at most 15 degrees, no stamina, still able to breathe and fuse in the air.
Palettes. Ice: core #F7FEFF, light #BFEFFF, mid #6FC8F2, dark #3E86C9, ink #16305C, accent lavender #C9C2FF. Storm: core #FFFBD6, light #FFE45C, mid #8E6BE8, dark #5B3BB0, ink #24124F, accent lime #C8F04A.

# MILESTONES 3 + 4 (owner is asleep, reviews in the morning; both milestones built in parallel)
Read first: docs/03-QUY-UOC.md (style, code rules), docs/05-BAI-HOC-KY-THUAT.md (Roblox traps), docs/02-CATALOG-THIET-KE.md (design; sections named below), docs/04-BAN-DO-CODE.md (code map).
Owner's newest words: adult dragons "look too gentle, I want them more imposing/majestic so the game fits many players, not only children"; "adult form must have effects around the dragon"; "the player's action when climbing onto a Youth dragon and onto an Adult dragon must be different"; models must be "extremely detailed, meticulous". Earlier: effects must never look stiff or frozen.
Baby stays cute. No gore, no horror, nobody gets hurt.

## Working rules
- 2 CPU cores shared by six teams. One render at a time per team, low samples while iterating (<= 640x480, <= 6 samples), final review sheets <= 2000 px wide. Use `nice -n 10` for Blender. Clean up temp files.
- Edit ONLY files you own. Need a change elsewhere: write it in status/<TEAM>.md under "REQUESTS" (lead reads it) and keep going with a fallback so nothing breaks.
- `./check.sh` type-checks the whole tree: ignore errors in other teams' files while they work, yours must be clean. Do not delete build.rbxlx.
- Every module must survive another team's module being absent (pcall require / FindFirstChild).
- Tests: own test file tests/<team>.luau (lune). Do not edit tests/run.luau or tests/sim.luau unless you are CODE.
- When finished: write status/<TEAM>.md (Vietnamese, short: what exists, how to test, known gaps, REQUESTS), last line exactly `DONE`. Be honest about gaps.
- No Studio access, no internet assets, no computer tools, no publishing, no spawning agents.

## Teams and files
| Team | Owns |
|---|---|
| ADULT | art/adult/**, MeshData/DragonAdult*.luau, src/client/AdultAnimator.luau, src/client/YouthAnimator.luau, art/youth/** |
| SPECIES | art/species/**, art/dragon/**, src/client/DragonAnimator.luau, src/client/Species/** , MeshData/Egg*.luau, MeshData/Orn*.luau |
| VFX | src/client/Vfx/**, art/vfx/**, MeshData/Vfx* |
| RIDE | src/client/{DragonController,DragonFactory,RideController,RideCamera,FlightModel,Placeholders}.luau, src/client/Rider/** |
| CODE | src/server/** except World, src/shared/{Config,Types,Remotes,*Rules,Species,...}.luau, all other src/client/*.luau (Main, Hud, UiKit, Strings, panels...), tests/run.luau, tests/sim.luau |
| WORLD | src/server/World/**, src/client/WorldView.luau, src/shared/WorldLayout.luau, src/client/World/**, art/world/**, MeshData/World*.luau |
| AUDIO | src/client/Audio/**, art/audio/** |
| LEAD | MeshLoader, meshpack, CinemaCamera, default.project.json, check.sh, docs/** |

## Player attributes (server sets, everyone reads)
Element, Stage ("Baby"|"Youth"|"Adult"), Level, Xp, Mounted, HelperElement, Idle, Zone_<id> as before; NEW: `Species` (string id, e.g. "FireCommon"), `Rarity` ("Common"|"Rare"|"Epic"|"Legendary"|"Mythic"), `DragonName` (string key from list), `Nest` (number 1..16).
Species ids = Element .. Rarity (20 ids). src/shared/Species.luau (CODE): `Species.get(id) -> { id, element, rarity, name = {vi, en}, basePower }`, `Species.list`, `Species.RARITIES` ordered, `Species.rarityColor[rarity]`. Names: table in catalog section 3.

## Look per species
MeshLoader.create(data, part, look: {key: string, recolor: (Color3)->Color3}?) — LEAD, ready now. Cached per key.
SPECIES team: src/client/Species/SpeciesLook.luau
  SpeciesLook.of(speciesId: string?, stage: string) -> Look?          -- nil for Common (original colours)
  SpeciesLook.dress(dragon, speciesId, stage) -> { Update: (self, dt) -> (), Destroy: (self) -> () }   -- ornaments welded to bones (Rare+: small; Mythic: spectacular); find bones with dragon.model:FindFirstChild(name, true)
All three animators get a 4th parameter: `Animator.new(element, parent, quality, look: Look?)`, pass it to MeshLoader.create for both mesh and outline.
Bone names shared by all stages for ornaments: Head, Neck1, Neck2, Spine1, Spine2, Tail1.. (baby may lack some: skip politely).

## Adult dragon — ADULT team
Data names DragonAdult{Fire,Wind,Ice,Storm}. AdultAnimator.new(element, parent, quality, look) with the complete YouthAnimator interface (SetTarget, SetState, SetFlight, SetBreathing, SetRidden, GetSeat, GetMouth, Update, Destroy, model, rootRest). Size about 33 studs long (approved sketch: art/adult_sketch, renders/phac-thao-*.png).
New for BOTH YouthAnimator and AdultAnimator:
  states "Bow" (lower chest, neck and head so a rider can climb on; hold until state changes) and "Roar" (rear up/lift head, jaw wide, mane flares, about 1.6 s then holds a proud stance)
  dragon:GetAnchor(name: string): CFrame  -- world, live: "Head","HeadTop","Muzzle","Neck","Chest","Back","Hip","TailMid","TailTip","PawFL","PawFR","PawBL","PawBR","EyeL","EyeR"; LookVector = forward along the body
  dragon:GetSpine(u: number): (CFrame, number)  -- u 0 = head .. 1 = tail tip; CFrame on the spine axis (LookVector towards head, UpVector = back side) and body radius there. Must be cheap: called up to 40 times per frame by the aura.
  dragon:SetAim(target: Vector3?)  -- head and neck turn towards the target within natural limits (yaw +-100 deg split over neck and head), nil = forward. GetMouth follows. Fixes "breathes backwards".
Riders: stage "Adult" seat is on the shoulders behind the mane, visible, not swallowed by it.

## Mounting and riding — RIDE team
Youth = playful, friendly. Adult = heroic, epic. Two clearly different choreographies AND two riding poses. All client-side and procedural (Motor6D.Transform per frame, or equivalent), no uploaded animations, seen by every client for every rider. R15 first, R6 fallback. 
src/client/Rider/RiderPose.luau (pose library and blending), src/client/Rider/MountChoreo.luau (timelines). Physical root of the local player stays valid for the server's MotionRules; server flow (attribute Mounted) stays as is.
RIDE wires AdultAnimator, SpeciesLook, Aura and MountFx into DragonFactory/DragonController.

## Effects — VFX team
Vfx/Aura.luau: Aura.attach(dragon, element, opts: { quality: string, reduced: boolean, rarity: string?, mine: boolean }) -> { Update(self, dt, info: { speed: number, flying: boolean, breathing: boolean, distance: number }), SetVisible(self, on), Pulse(self) , Destroy(self) }   -- always-on effect around ADULT dragons
Vfx/Ascend.luau: Ascend.play(getCFrame: () -> CFrame, element, opts) -> { reveal: number }  -- level-25 transformation; `reveal` = seconds from start when the new body must appear
Vfx/MountFx.luau: MountFx.play(kind: "YouthHop"|"YouthSit"|"AdultLeap"|"AdultLand"|"AdultRoar"|"Dismount", cf: CFrame, element, opts)
Vfx/HatchFx.luau: HatchFx.crack(cf, element, rarity, step 1..3, opts); HatchFx.burst(cf, element, rarity, opts); HatchFx.pillar(position, rarity, opts) for Legendary+
opts always has { quality, reduced }.

## Eggs — SPECIES team
MeshData/Egg{Fire,Wind,Ice,Storm}.luau, src/client/Species/EggView.luau: EggView.new(element, rarity?, parent, quality) -> { model, SetPose(cf), SetCrack(step 0..3), Wobble(strength), Glow(color, amount), Open(), Update(dt), Destroy() }

## Progression — CODE team (catalog sections 3, 7, 9, 11)
ProfileRepository (DataStore, session lock, schemaVersion, UpdateAsync, save every 180 s / leave / BindToClose; graceful in-memory mode when DataStore is unavailable, with a visible notice), EggService (pity 40), DragonService (own several dragons, change main dragon at half level rule, lock, release duplicates for XP, name from list), NestService (assign 16 nests), zone 2 numbers. UI: egg stand panel with odds, hatch scene (client/HatchScene.luau using EggView + HatchFx), Sổ Tay Rồng (20 species, silhouettes for unknown), dragon list. Settings gains Music and Sound toggles.

## World — WORLD team (catalog section 6)
WorldBuilder.build(yard) keeps returning crystals but as { position: Vector3, zone: number }[] in field; exact: returns { crystals = {{position, zone}}, nests = {CFrame} (16, at the spot where the owner stands, looking at the nest's egg pedestal), eggStand = CFrame, handbook = CFrame }. CODE adapts Main.server.luau. RINGS stays.
Zone 2 "DongNgoc" (800 gold) replaces "BienMay": WORLD writes src/shared/WorldLayout.luau with `WorldLayout.Zones` (same shape as Config.Zones; CODE makes Config.Zones = WorldLayout.Zones), island positions etc.
src/server/World/NestKit.luau: NestKit.setOwner(index, displayName: string?, element: string?).

## Audio — AUDIO team
src/client/Audio/AudioController.luau: init(), step(dt), ui(name: "Click"|"Open"|"Close"|"Error"|"Buy"), play(name, position: Vector3?), setMusic(on), setSound(on). Subscribes by itself to Remotes and attributes. CODE calls init/step/ui/set*.
New remotes (CODE defines in Remotes.luau): client->server "HatchEgg"(element), "SelectDragon"(dragonId), "ReleaseDragon"(dragonId), "LockDragon"(dragonId, on), "NameDragon"(dragonId, nameKey), "GoToNest"(); server->client "Hatched"{ userId, dragonId, species, rarity, element, isNew, position }, "ProfileSync"(profile view).

## Luật sửa lỗi (Dương, 24/12)
Mỗi lỗi sửa xong phải thành một bài kiểm tra tự động: hỏng trên code cũ, đạt trên code mới. Ghi thêm một dòng vào `docs/05-BAI-HOC-KY-THUAT.md`.
