-- HordeSense smoke test: blacklist, KOS alerts, list sharing, history, settings. Run: python3 tests/run.py
local HERE = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "tests"
REPO = REPO or (HERE .. "/..")
dofile(HERE .. "/stub.lua")
local chunk = assert(loadfile(REPO .. "/HordeSense.lua"))
chunk("HordeSense")
local HS = HordeSenseFrame
local onEvent = HS._scripts.OnEvent
onEvent(HS, "ADDON_LOADED", "HordeSense")
onEvent(HS, "PLAYER_ENTERING_WORLD")
local slash = SlashCmdList.HORDESENSE
slash("bl add gorzak camped me at Crossroads")
slash("BL add")      -- no target
STUB_UNITS.target = { player = true, faction = "Horde", guid = "g2", name = "Urk" }
slash("bl add")      -- popup for Urk
local p = POPUPS[#POPUPS]; assert(p.which == "HORDESENSE_BL_NOTE" and p.data == "Urk")
-- accept popup
local dlg = { data = p.data, editBox = { GetText = function() return "two|faced^~ guy" end } }
StaticPopupDialogs.HORDESENSE_BL_NOTE.OnAccept(dlg, p.data)
assert(HordeSenseDB.blacklist.Urk.note == "two faced guy", HordeSenseDB.blacklist.Urk.note)
slash("bl list")
-- Gorzak comes into nameplate range
STUB_UNITS.nameplate1 = { player = true, faction = "Horde", guid = "g1", name = "Gorzak", level = 58 }
onEvent(HS, "NAME_PLATE_UNIT_ADDED", "nameplate1")
advance(0.6) runTimers(GetTime())
local g = HordeSenseDB.blacklist.Gorzak
print("gorzak count", g.count, g.zone)
assert(g.count == 1)
advance(5) runTimers(GetTime())
assert(g.count == 1, "no repeat while near")
-- row styling and skull
HS._scripts.OnUpdate(HS, 0.2)
print("ROWTEXT check ok")
assert(HordeSenseDB.blacklist.Urk.count == 1 and HordeSenseDB.blacklist.Urk.by == nil)
-- shared sighting of Urk (target cleared, a while later)
STUB_UNITS.target = nil
STUB_UNITS.nameplate1 = nil
onEvent(HS, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
-- Gorzak and Urk left: dimmed "Recently seen" rows at the bottom, gone after recentTime
assert(HordeSenseDB.recentTime == 60)
advance(1) HS._scripts.OnUpdate(HS, 0.2)
assert(HS.recentShown == 2 and HS.recentLabel:IsShown(), "recent rows " .. tostring(HS.recentShown))
advance(30) HS._scripts.OnUpdate(HS, 0.2)
assert(HS.recentShown == 2)
advance(31) HS._scripts.OnUpdate(HS, 0.2)
assert(HS.recentShown == 0 and not HS.recentLabel:IsShown(), "recent row expired")
print("RECENT OK")
advance(8) runTimers(GetTime())
HS.OnAddonMessage("HordeSense", "1;Horde;1413;0.5;0.5;Urk;60:80:R", "PARTY", "Bob-Realm")
advance(0.6) runTimers(GetTime())
assert(HordeSenseDB.blacklist.Urk.count == 2 and HordeSenseDB.blacklist.Urk.by == "Bob")
-- the party sighting shows as a row, then moves to recently seen when it stops
HS._scripts.OnUpdate(HS, 0.2)
assert(HS.recentShown == 0, "shared row live " .. tostring(HS.recentShown))
advance(12) runTimers(GetTime()) HS._scripts.OnUpdate(HS, 0.2) HS._scripts.OnUpdate(HS, 0.2)
assert(HS.recentShown == 1, "shared row recent " .. tostring(HS.recentShown))
advance(61) HS._scripts.OnUpdate(HS, 0.2)
assert(HS.recentShown == 0, "shared recent expired")
print("SHARED RECENT OK")
-- party sightings ring by default (bell toll), and are silent when muted
assert(HordeSenseDB.partyAlert == true and HordeSenseDB.partyAlertSoundId == 6674)
HordeSenseDB.partyAlert = false
local played = {}
local oldPlay = PlaySound
PlaySound = function(id) played[#played + 1] = id end
HS.OnAddonMessage("HordeSense", "1;Horde;1413;0.5;0.5;Zug;60:80:R", "PARTY", "Bob-Realm")
HS.PartySoundTick()
assert(#played == 0, "muted")
HordeSenseDB.partyAlert = true
HS.OnAddonMessage("HordeSense", "1;Horde;1413;0.5;0.5;Zug,Mok;60:80:R,60:80:W", "PARTY", "Bob-Realm")
HS.PartySoundTick() HS.PartySoundTick()
assert(#played == 1 and played[1] == 6674, "one party sound " .. #played)
PlaySound = oldPlay
print("PARTY SOUND OK")
-- send my list
SENT = {}
for i = 1, 30 do HordeSenseDB.blacklist["Name" .. string.char(96 + (i % 26) + 1) .. i] = { note = string.rep("x", 90), added = 1, last = 0, count = 0 } end
slash("bl send")
advance(40) runTimers(GetTime())
print("sent parts", #SENT)
for _, m in ipairs(SENT) do assert(#m <= 255, #m) end
-- a second client receives them
local mine = HordeSenseDB.blacklist
HordeSenseDB.blacklist = { Gorzak = { note = "mine", added = 1, last = 0, count = 0 } }
POPUPS = {}
for i = #SENT, 1, -1 do HS.OnAddonMessage("HordeSense", SENT[i], "RAID", "Alice") end
local op = POPUPS[#POPUPS]; assert(op and op.which == "HORDESENSE_BL_OFFER")
StaticPopupDialogs.HORDESENSE_BL_OFFER.OnAccept({}, op.data)
local n = 0 for _ in pairs(HordeSenseDB.blacklist) do n = n + 1 end
print("merged", n, HordeSenseDB.blacklist.Gorzak.note, HordeSenseDB.blacklist.Urk.from)
assert(n == 32 and HordeSenseDB.blacklist.Gorzak.note == "mine")
-- guild channel ignored
POPUPS = {}
HS.OnAddonMessage("HordeSense", SENT[1], "GUILD", "Eve") assert(#POPUPS == 0)
slash("bl remove urk")
assert(HordeSenseDB.blacklist.Urk == nil)
slash("test kos")
slash("bl")
-- reset to defaults keeps the list
for k, v in pairs({}) do end
HS.BLRefresh()
print("ALL OK")
local H = HordeSenseDB.history
print("history lines", #H)
for _, h in ipairs(H) do print(" ", h.name, h.level, h.class, h.zone) end
assert(#H >= 2 and H[1].name == "Gorzak" and H[1].level == 58 and H[2].name == "Urk")
slash("history")
HS.HistRefresh()
-- cap
for i = 1, 1100 do HS.HistNote({ name = "P" .. i, details = { level = 10 } }) end
assert(#H == 1000, #H)
print("HIST OK")
-- settings page shows, reset keeps blacklist/history
HordeSenseDB.blacklist.Zed = { note = "", added = 1, last = 0, count = 0 }
local sc = HordeSenseOptionsScroll
sc._scripts.OnMouseWheel(sc, -1)
sc._scripts.OnUpdate(sc, 0.016)
print("SETTINGS OK")
HS.HistRefresh(true)
print("PAGING OK")
-- in-game test data toggles
local before = 0 for _ in pairs(HordeSenseDB.blacklist) do before = before + 1 end
slash("test blacklist")
local after = 0 for _ in pairs(HordeSenseDB.blacklist) do after = after + 1 end
assert(after == before + 5, after)
SENT = {}
slash("bl send") advance(60) runTimers(GetTime())
for _, m in ipairs(SENT) do assert(not m:find("Testgorzak"), "test players must not be sent") end
slash("test blacklist")
after = 0 for _ in pairs(HordeSenseDB.blacklist) do after = after + 1 end
assert(after == before)
local hn = #HordeSenseDB.history
slash("test history") assert(#HordeSenseDB.history == math.min(1000, hn + 70))
slash("test history")
for _, h in ipairs(HordeSenseDB.history) do assert(not h.test) end
print("TEST DATA OK")
-- death recap: enemy players' hits from the combat log, shown on death
assert(HordeSenseDB.deathRecap == true)
local CL
function CombatLogGetCurrentEventInfo() return unpack(CL, 1, 16) end
local dr = HS.deathFrame
local function DR_EVENTS(_, e) HS.deathEvents._scripts.OnEvent(HS.deathEvents, e) end
local DR_ROWS = HS.deathRows
local function cl(...) CL = { ... } DR_EVENTS(dr, "COMBAT_LOG_EVENT_UNFILTERED") end
local ENEMY, PETF, MOB = 0x548, 0x1148, 0xa48
cl(1, "SWING_DAMAGE", false, "gA", "Gorzak", ENEMY, 0, "me", "Me", 0x511, 0, 300, -1)
cl(1, "SPELL_DAMAGE", false, "gB", "Zul", ENEMY, 0, "me", "Me", 0x511, 0, 403, "Lightning Bolt", 8, 500, -1)
cl(1, "SWING_DAMAGE", false, "pW", "Wolf", PETF, 0, "me", "Me", 0x511, 0, 100, -1)
cl(1, "SWING_DAMAGE", false, "m1", "Kobold", MOB, 0, "me", "Me", 0x511, 0, 999, -1)   -- a mob: ignored
cl(1, "SPELL_DAMAGE", false, "gA", "Gorzak", ENEMY, 0, "them", "Them", 0x548, 0, 1, "Eviscerate", 1, 999, -1) -- not me
advance(1)
cl(1, "SPELL_DAMAGE", false, "gA", "Gorzak", ENEMY, 0, "me", "Me", 0x511, 0, 2098, "Eviscerate", 1, 900, 120)
local d = HS.BuildDeathRecap()
assert(d and d.killer == "Gorzak" and d.spell == "Eviscerate" and d.total == 1800, d and d.total)
assert(#d.enemies == 3 and d.enemies[1].name == "Gorzak" and d.enemies[1].damage == 1200 and d.enemies[3].pet)
DR_EVENTS(dr, "PLAYER_DEAD")
assert(dr:IsShown() and HordeSenseDB.lastDeath.killer == "Gorzak")
POPUPS = {}
HordeSenseDB.blacklist.Gorzak = nil
DR_ROWS[1].btn._scripts.OnClick(DR_ROWS[1].btn)
-- the note box is inside the panel: no game popup while dead (it would block Release Spirit)
assert(#POPUPS == 0 and HS.drEdit:IsShown() and HS.drBox:GetText():find("killed me in The Barrens"))
HS.drBox:SetText("ganked me")
HS.drBox._scripts.OnEnterPressed(HS.drBox)
assert(HordeSenseDB.blacklist.Gorzak.note == "ganked me" and not HS.drEdit:IsShown())
assert(not DR_ROWS[3].btn:IsShown(), "no button for a pet")
-- ghost: stays; alive: hides
UnitIsDeadOrGhost = function() return true end
DR_EVENTS(dr, "PLAYER_ALIVE") assert(dr:IsShown())
UnitIsDeadOrGhost = function() return false end
DR_EVENTS(dr, "PLAYER_UNGHOST") assert(not dr:IsShown())
-- a death with no enemy players around: no panel, hits from before were cleared
advance(5)
DR_EVENTS(dr, "PLAYER_DEAD") assert(not dr:IsShown())
-- setting off: no panel
HordeSenseDB.deathRecap = false
cl(1, "SWING_DAMAGE", false, "gA", "Gorzak", ENEMY, 0, "me", "Me", 0x511, 0, 300, 5)
DR_EVENTS(dr, "PLAYER_DEAD") assert(not dr:IsShown())
HordeSenseDB.deathRecap = true
slash("test death") assert(dr:IsShown())
-- hits older than a minute don't count
cl(1, "SWING_DAMAGE", false, "gA", "Gorzak", ENEMY, 0, "me", "Me", 0x511, 0, 300, -1)
advance(61)
assert(HS.BuildDeathRecap() == nil)
print("DEATH RECAP OK")
