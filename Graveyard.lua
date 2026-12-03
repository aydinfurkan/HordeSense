-- HordeSense graveyard: a pixel-art graveyard window. Every Horde player
-- you fought gets a grave labelled "kills / deaths" (how often you killed
-- them / how often they killed you). The graveyard levels up from 1 to 100
-- with your total kills: level L needs L*L kills (level 100 = 10,000), and
-- every level adds a new decoration.
--
-- WoW Forever does not let addons read the combat log, so kills and deaths
-- are worked out from what addons can see:
--   kills:  the game's "X dies, honorable kill" message, or an enemy player
--           you were targeting who dies in front of you (seen dead for 3
--           seconds, so a hunter's Feign Death doesn't count);
--   deaths: when you die, the Horde player who was targeting you at that
--           moment (the one on you longest if there were several).
-- Saved per account in HordeSenseDB.graves (name -> { k, d, ... }).

local HS = HordeSenseFrame
if not HS or not HS.GY_ART then return end
local ART = HS.GY_ART
local TEX = "Interface\\AddOns\\HordeSense\\Graveyard"
local PX = 2                    -- screen units per art pixel
local SW, SH = 320, 200         -- the scene, in art pixels
local HEAD = 72                 -- header height
local EDGE = 6
local FONT = "Fonts\\FRIZQT__.TTF"
local MAX_LEVEL = 100
local GY = {}
HS.GY = GY

local function DB() return HS.DB and HS.DB() end
local function Usable(v) return HS.Usable(v) end

function GY.Data()
    local db = DB()
    if not db then return nil end
    if type(db.graves) ~= "table" then db.graves = {} end
    db.gyKills = tonumber(db.gyKills) or 0
    db.gyDeaths = tonumber(db.gyDeaths) or 0
    return db
end

-- level from total kills: level L at L*L kills, 100 at 10,000
function GY.Level(kills)
    local l = math.floor(math.sqrt(math.max(0, kills or 0)) + 1e-9)
    return math.max(1, math.min(MAX_LEVEL, l))
end
function GY.KillsFor(level) return level * level end

----------------------------------------------------------------------
-- What each level adds: { sprite, x, y (bottom centre, art pixels),
-- layer, name }. Layers: sky, far (behind the fence), mid (fence line),
-- side (the left and right edges), front (the bottom row), fx (moving).
----------------------------------------------------------------------
local UNLOCKS = {
    { "gate",       160, 98,  "mid",   "Iron gate" },               -- 1
    { "candle",      12, 199, "front", "Candle" },
    { "fence",      133, 97,  "mid",   "Fence" },
    { "fence",      187, 97,  "mid",   "Fence" },
    { "crow",       146, 67,  "mid",   "Crow on the gate" },        -- 5
    { "mushroom",    40, 199, "front", "Mushroom" },
    { "fence",      117, 97,  "mid",   "Fence" },
    { "lantern",    306, 152, "side",  "Lantern" },
    { "fence",      203, 97,  "mid",   "Fence" },
    { "tree",        34, 93,  "far",   "Dead tree" },               -- 10
    { "pumpkin",    290, 199, "front", "Pumpkin" },
    { "fence",      101, 97,  "mid",   "Fence" },
    { "skulls",      70, 199, "front", "Pile of skulls" },
    { "fence",      219, 97,  "mid",   "Fence" },
    { "bat",         90, 30,  "fx",    "Bat" },                     -- 15
    { "candle",     250, 199, "front", "Candle" },
    { "fence",       85, 97,  "mid",   "Fence" },
    { "bush",       131, 92,  "far",   "Dead bush" },
    { "fence",      235, 97,  "mid",   "Fence" },
    { "mausoleum",   80, 92,  "far",   "Mausoleum" },               -- 20
    { "wisp",       120, 150, "fx",    "Wisp" },
    { "fence",       69, 97,  "mid",   "Fence" },
    { "shovel",      14, 152, "side",  "Shovel" },
    { "fence",      251, 97,  "mid",   "Fence" },
    { "chapel",     160, 91,  "far",   "Chapel" },                  -- 25
    { "torch",       12, 126, "side",  "Torch" },
    { "fence",       53, 97,  "mid",   "Fence" },
    { "crow",       236, 83,  "mid",   "Crow on the fence" },
    { "fence",      267, 97,  "mid",   "Fence" },
    { "belltower",  246, 93,  "far",   "Bell tower" },              -- 30
    { "fireflies",    0, 0,   "fx",    "Fireflies" },
    { "fence",       37, 97,  "mid",   "Fence" },
    { "mushrooms",  120, 199, "front", "Mushroom ring" },
    { "fence",      283, 97,  "mid",   "Fence" },
    { "ghost",       60, 140, "fx",    "Ghost" },                   -- 35
    { "bones",      200, 199, "front", "Bones" },
    { "fence",       21, 97,  "mid",   "Fence" },
    { "coffin",     308, 122, "side",  "Leaning coffin" },
    { "fence",      299, 97,  "mid",   "Fence" },
    { "angel",      206, 93,  "far",   "Stone angel" },             -- 40
    { "fog",          0, 0,   "fx",    "Graveyard fog" },
    { "candle",     150, 199, "front", "Candle" },
    { "fence",        5, 97,  "mid",   "Fence" },
    { "well",       116, 93,  "far",   "Old well" },
    { "bat",        230, 44,  "fx",    "Another bat" },             -- 45
    { "hand",       306, 185, "side",  "Restless hand" },
    { "fence",      315, 97,  "mid",   "Fence" },
    { "pumpkin",     96, 199, "front", "Pumpkin" },
    { "star_big",    40, 22,  "sky",   "Bright star" },
    { "reaper",     276, 93,  "far",   "Reaper statue" },           -- 50
    { "cauldron",   232, 199, "front", "Witch's cauldron" },
    { "star",       120, 14,  "sky",   "Star" },
    { "web",         64, 78,  "mid",   "Cobweb" },
    { "candle",     166, 199, "front", "Candle" },
    { "fireflies",    0, 0,   "fx",    "More fireflies" },          -- 55
    { "crow",       100, 82,  "mid",   "Another crow" },
    { "sign",       308, 199, "front", "RIP sign" },
    { "shooting",     0, 0,   "fx",    "Shooting star" },
    { "mushroom",    56, 199, "front", "Mushroom" },
    { "tree",       304, 93,  "far",   "Second dead tree" },        -- 60
    { "wisp",       260, 120, "fx",    "Second wisp" },
    { "skulls",     216, 199, "front", "Skulls" },
    { "star",       196, 12,  "sky",   "Star" },
    { "ghost",      236, 146, "fx",    "Second ghost" },
    { "candle",      84, 199, "front", "Candle" },                  -- 65
    { "bat",        160, 22,  "fx",    "Third bat" },
    { "torch",       14, 178, "side",  "Second torch" },
    { "pumpkin",    136, 199, "front", "Pumpkin" },
    { "star",       300, 52,  "sky",   "Star" },
    { "crow",       284, 82,  "mid",   "Crow" },                    -- 70
    { "fireflies",    0, 0,   "fx",    "Firefly swarm" },
    { "bones",      108, 199, "front", "Bones" },
    { "star_big",   222, 18,  "sky",   "Bright star" },
    { "mushroom",   182, 199, "front", "Mushroom" },
    { "banner",     128, 98,  "mid",   "Captured Alliance banner" }, -- 75
    { "wisp",        40, 120, "fx",    "Third wisp" },
    { "candle",     266, 199, "front", "Candle" },
    { "star",        80, 8,   "sky",   "Star" },
    { "skulls",      14, 107, "side",  "Skulls" },
    { "lantern",    192, 199, "front", "Lantern" },                 -- 80
    { "bat",         50, 50,  "fx",    "Fourth bat" },
    { "fireflies",    0, 0,   "fx",    "Fireflies" },
    { "star",       160, 40,  "sky",   "Star" },
    { "hand",        26, 199, "front", "Restless hand" },
    { "ghost",      150, 120, "fx",    "Third ghost" },             -- 85
    { "pumpkin",    280, 199, "front", "Pumpkin" },
    { "shooting",     0, 0,   "fx",    "More shooting stars" },
    { "star",        18, 44,  "sky",   "Star" },
    { "crow",       316, 82,  "mid",   "Crow" },
    { "cauldron",    68, 199, "front", "Second cauldron" },         -- 90
    { "star_big",   300, 12,  "sky",   "Bright star" },
    { "wisp",       200, 160, "fx",    "Fourth wisp" },
    { "candle",     244, 199, "front", "Candle" },
    { "fireflies",    0, 0,   "fx",    "Firefly cloud" },
    { "banner",     192, 98,  "mid",   "Second Alliance banner" },  -- 95
    { "ghost",       30, 160, "fx",    "Fourth ghost" },
    { "star",       250, 6,   "sky",   "Star" },
    { "bat",        280, 30,  "fx",    "Bat swarm" },
    { "fog",          0, 0,   "fx",    "Thick fog" },
    { "bloodmoon",  262, 32,  "sky",   "Blood moon" },              -- 100
}
GY.UNLOCKS = UNLOCKS

-- per sprite: seconds per animation frame (and frame order if not 1..n)
local ANIM = {
    candle = { 0.12 }, torch = { 0.1 }, lantern = { 0.7 }, pumpkin = { 0.9 },
    cauldron = { 0.22 }, bat = { 0.12 }, wisp = { 0.25 }, ghost = { 0.45 },
    nemesis = { 0.4 }, hand = { 0.6 }, banner = { 0.4 }, chapel = { 1.6 },
    belltower = { 0.35 },
}

----------------------------------------------------------------------
-- Drawing helpers
----------------------------------------------------------------------
local function SetFrame(tex, name, frame)
    local s = ART.sprites[name]
    local f = s[frame or 1] or s[1]
    local n = ART.size
    tex:SetTexCoord(f[1] / n, (f[1] + s.w) / n, f[2] / n, (f[2] + s.h) / n)
end

local function NewTex(parent, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    -- nearest filtering keeps the pixels sharp
    if not pcall(t.SetTexture, t, TEX, nil, nil, "NEAREST") then t:SetTexture(TEX) end
    if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
    if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
    return t
end

-- a sprite whose bottom centre sits at (x, y) in art pixels
local function Sprite(parent, anchor, name, x, y, layer, sub)
    local s = ART.sprites[name]
    local t = NewTex(parent, layer, sub)
    t:SetSize(s.w * PX, s.h * PX)
    t.sprite = name
    SetFrame(t, name, 1)
    if anchor then t:SetPoint("BOTTOM", anchor, "TOPLEFT", x * PX, -y * PX) end
    return t
end

local function Place(t, anchor, x, y)
    t:ClearAllPoints()
    t:SetPoint("BOTTOM", anchor, "TOPLEFT", math.floor(x + 0.5) * PX, -math.floor(y + 0.5) * PX)
end

local function PixelFont(fs, size, flags)
    if not pcall(fs.SetFont, fs, FONT, size, flags or "OUTLINE, MONOCHROME") then
        pcall(fs.SetFont, fs, FONT, size, "OUTLINE")
    end
    if fs.SetShadowOffset then fs:SetShadowOffset(PX / 2, -PX / 2) end
end

local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end

----------------------------------------------------------------------
-- Records
----------------------------------------------------------------------
local recent = {}   -- name -> time of the last kill counted (no double counts)

local function Fill(e, info)
    if not info then return end
    if Usable(info.level) and info.level and info.level > 0 then e.lv = info.level end
    e.class = info.class or e.class
    e.classTag = info.classTag or e.classTag
end

-- level and class of a player: HordeSense's sightings, else the history
local function InfoFor(name)
    for _, e in pairs(HS.seen) do
        if e.name == name and not e.fake and e.details then return e.details end
    end
    local db = DB()
    local list = db and db.history
    if list then
        for k = #list, math.max(1, #list - 300), -1 do
            local h = list[k]
            if h.name == name and not h.test then return h end
        end
    end
end

local function Entry(name)
    local db = GY.Data()
    local e = db.graves[name]
    if not e then
        e = { k = 0, d = 0, first = time() }
        db.graves[name] = e
    end
    e.last = time()
    local zone = GetZoneText and GetZoneText()
    if Usable(zone) and zone ~= "" then e.zone = zone end
    return e
end

local function Say(msg)
    local db = DB()
    if db and db.gyChat then HS.Print(msg) end
end

local function Counts(e)
    return ("|cff55ff55%d|r/|cffff5555%d|r"):format(e.k or 0, e.d or 0)
end

function GY.AddKill(name, info, how)
    name = HS.BLNorm and HS.BLNorm(name) or name
    local db = GY.Data()
    if not db or not name or name == "?" then return end
    local now = GetTime()
    if recent[name] and now - recent[name] < 60 then return end
    recent[name] = now
    local e = Entry(name)
    e.k = (e.k or 0) + 1
    Fill(e, info or InfoFor(name))
    local before = GY.Level(db.gyKills)
    db.gyKills = db.gyKills + 1
    local after = GY.Level(db.gyKills)
    Say(("+1 grave for %s (%s)"):format(name, Counts(e)))
    if GY.Debug then GY.Debug("kill counted from " .. tostring(how or "?")) end
    if after > before then GY.LevelUp(after) end
    GY.Refresh()
end

function GY.AddDeath(name, info)
    name = HS.BLNorm and HS.BLNorm(name) or name
    local db = GY.Data()
    if not db or not name or name == "?" then return end
    local e = Entry(name)
    e.d = (e.d or 0) + 1
    Fill(e, info or InfoFor(name))
    db.gyDeaths = db.gyDeaths + 1
    Say(("killed by %s? (%s)"):format(name, Counts(e)))
    GY.Refresh()
end

----------------------------------------------------------------------
-- Watching for kills and deaths
----------------------------------------------------------------------
do
    local TOKENS = { "target", "focus", "mouseover" }
    local CONFIRM = 3     -- seconds dead before a kill counts (Feign Death)
    local MINE = 15       -- I targeted them this recently
    local aliveAt = {}    -- guid -> last time seen alive
    local targetAt = {}   -- guid -> last time I had them targeted
    local pending = {}    -- guid -> { at, name, info }
    local marks = {}      -- guid -> { first, last }: targeting me

    local function IsDead(unit)
        local ok, d = pcall(UnitIsDeadOrGhost, unit)
        return ok and Usable(d) and d or false
    end

    local died = {}       -- guid -> { at, name, info, mine }: enemies seen dying

    local function Debug(msg)
        if GY.debug then HS.Print("|cff88ccff[gy]|r " .. msg) end
    end
    GY.Debug = Debug

    local function Look(unit, now)
        if not UnitExists(unit) then return end
        local g = UnitGUID(unit)
        if not Usable(g) then return end
        local e = HS.seen[g]
        if not e or e.fake or not e.name or e.name == "?" then return end
        if not IsDead(unit) then
            aliveAt[g] = now
            pending[g] = nil   -- up again: it was Feign Death
            died[g] = nil
        elseif aliveAt[g] and now - aliveAt[g] < 2 then
            GY.Died(g, now)
        end
    end

    function GY.Tick(now)
        local db = DB()
        if not db or not db.gyTrack or not HS.On() then return end
        now = now or GetTime()
        local t = UnitGUID("target")
        if Usable(t) and HS.seen[t] then targetAt[t] = now end
        for unit in pairs(HS.plateOwner) do Look(unit, now) end
        for i = 1, #TOKENS do Look(TOKENS[i], now) end
        for g, p in pairs(pending) do
            if now - p.at >= CONFIRM then
                pending[g] = nil
                if not (aliveAt[g] and aliveAt[g] > p.at) then GY.AddKill(p.name, p.info, "seen") end
            end
        end
        -- who is targeting me (for deaths)
        if HS.IsTargetingMe then
            for g, e in pairs(HS.seen) do
                if not e.fake and e.name and HS.IsTargetingMe(g) then
                    local m = marks[g]
                    if not m or now - m.last > 5 then m = { first = now } marks[g] = m end
                    m.last = now
                    m.name = e.name
                    m.info = e.details
                end
            end
        end
        if math.random() < 0.02 then   -- now and then: forget old entries
            for g, v in pairs(aliveAt) do if now - v > 120 then aliveAt[g] = nil end end
            for g, v in pairs(targetAt) do if now - v > 120 then targetAt[g] = nil end end
            for g, m in pairs(marks) do if now - m.last > 60 then marks[g] = nil end end
            for g, d in pairs(died) do if now - d.at > 120 then died[g] = nil end end
        end
    end
    C_Timer.NewTicker(0.25, function() HS.Safe("graveyard", GY.Tick) end)

    -- The game counted an honorable kill (PLAYER_PVP_KILLS_CHANGED) but
    -- didn't say who: the enemy we just saw die, the one I targeted first.
    function GY.CreditRecentDeath(now)
        now = now or GetTime()
        local best
        for g, d in pairs(died) do
            if not d.counted and now - d.at <= 6
                and (not best or (d.mine and not best.mine) or (d.mine == best.mine and d.at > best.at)) then
                best = d
                best.g = g
            end
        end
        if not best then Debug("honorable kill, but nobody seen dying") return end
        best.counted = true
        pending[best.g] = nil
        GY.AddKill(best.name, best.info, "hk")
    end

    -- the killing blow from the game's death recap, if this client has it
    -- and hands the values out: name and GUID of who hit last
    function GY.RecapKiller()
        local get = (C_DeathRecap and C_DeathRecap.GetRecapEvents) or DeathRecap_GetEvents
        if not get then return nil, "no death recap API" end
        local ok, events = pcall(get)
        if not ok or type(events) ~= "table" or #events == 0 then return nil, "no recap events" end
        local last, lastT
        for i, ev in ipairs(events) do
            local t = ev.timestamp
            if not Usable(t) then t = -i end   -- unknown time: keep the list order
            if not lastT or t > lastT then last, lastT = ev, t end
        end
        local g, name = last.sourceGUID, last.sourceName
        if not Usable(g) or not Usable(name) then return nil, "recap values are hidden" end
        if type(g) ~= "string" or type(name) ~= "string" then return nil, "recap has no source" end
        return { guid = g, name = name, player = g:find("^Player%-") ~= nil, pet = g:find("^Pet%-") ~= nil }
    end

    -- without a usable death recap: the one enemy player who had me targeted
    -- in the last 6 seconds. If several did, don't guess.
    function GY.Killer(now)
        now = now or GetTime()
        local one, n = nil, 0
        for _, m in pairs(marks) do
            if now - m.last <= 6 then one, n = m, n + 1 end
        end
        if n == 1 then return one end
        if n > 1 then Debug(("%d players had you targeted: not guessing"):format(n)) end
    end

    -- a name for a player GUID: our sightings, else the game's player cache
    local function NameOf(guid)
        local e = HS.seen[guid]
        if e and e.name and e.name ~= "?" then return e.name, e.details end
        if GetPlayerInfoByGUID then
            local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, guid)
            if ok and Usable(name) and type(name) == "string" and name ~= "" then return name end
        end
    end
    GY.NameOf = NameOf

    -- an enemy we know died (UNIT_DIED / UNIT_DEATH, or seen dead)
    local function Died(g, now)
        if died[g] then return end
        local e = HS.seen[g]
        if not e or e.fake or not e.name or e.name == "?" then return end
        local mine = targetAt[g] and now - targetAt[g] <= MINE
        died[g] = { at = now, name = e.name, info = e.details, mine = mine }
        Debug(("%s died (%s)"):format(e.name, mine and "you had them targeted" or "not your target"))
        if mine and not pending[g] then pending[g] = { at = now, name = e.name, info = e.details } end
    end
    GY.Died = Died

    -- "Gorzak dies, honorable kill Rank: Scout (Estimated Honor Points: 12)"
    local patterns = {}
    for _, key in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK", "COMBATLOG_HONORGAIN_EXHAUSTION1" }) do
        local s = _G[key]
        if type(s) == "string" and s:find("%%s") then
            s = s:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.-)"):gsub("%%%%d", "%%d+")
            patterns[#patterns + 1] = "^" .. s
        end
    end
    patterns[#patterns + 1] = "^(.-) dies, honorable kill"
    function GY.HonorName(msg)
        if not Usable(msg) or type(msg) ~= "string" then return nil end
        for _, p in ipairs(patterns) do
            local name = msg:match(p)
            if name and name ~= "" then return name end
        end
    end

    local ev = CreateFrame("Frame")
    GY.events = ev
    ev:RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN")
    ev:RegisterEvent("PLAYER_PVP_KILLS_CHANGED")
    ev:RegisterEvent("PLAYER_DEAD")
    -- the game's own kill events (newer engine; the combat log is closed)
    GY.hasPartyKill = pcall(ev.RegisterEvent, ev, "PARTY_KILL")
    GY.hasUnitDied = pcall(ev.RegisterEvent, ev, "UNIT_DIED") or pcall(ev.RegisterEvent, ev, "UNIT_DEATH")
    local hks       -- honorable kills this session, as last read
    local function SessionHKs()
        if not GetPVPSessionStats then return nil end
        local ok, n = pcall(GetPVPSessionStats)
        if ok and Usable(n) and type(n) == "number" then return n end
    end
    local honorAt = 0
    ev:SetScript("OnEvent", function(_, event, msg, arg2)
        local db = DB()
        if not db or not db.gyTrack or not HS.On() then return end
        if event == "PARTY_KILL" then
            -- a killing blow by me or my group: attacker GUID, victim GUID
            local attacker, victim = msg, arg2
            if not Usable(attacker) or not Usable(victim) or type(victim) ~= "string" then
                Debug("kill event with hidden names") return
            end
            local me, pet = UnitGUID("player"), UnitGUID("pet")
            local name, info = NameOf(victim)
            Debug(("kill event: %s by %s"):format(tostring(name or victim),
                attacker == me and "you" or (attacker == pet and "your pet") or "your group"))
            if not victim:find("^Player%-") or not name then return end
            if attacker ~= me and not (Usable(pet) and attacker == pet) then return end
            pending[victim] = nil
            if died[victim] then died[victim].counted = true end
            HS.Safe("graveyard", GY.AddKill, name, info, "killing blow")
        elseif event == "UNIT_DIED" or event == "UNIT_DEATH" then
            if Usable(msg) and type(msg) == "string" then Died(msg, GetTime()) end
        elseif event == "CHAT_MSG_COMBAT_HONOR_GAIN" then
            local name = GY.HonorName(msg)
            Debug("honor message: " .. (name and ("kill of " .. name) or "no name in it"))
            if not name then return end
            honorAt = GetTime()
            for g, p in pairs(pending) do
                if p.name == name then pending[g] = nil end
            end
            for _, d in pairs(died) do
                if d.name == name then d.counted = true end
            end
            HS.Safe("graveyard", GY.AddKill, name, nil, "honor")
        elseif event == "PLAYER_PVP_KILLS_CHANGED" then
            local n = SessionHKs()
            local more = n and hks and n > hks
            Debug(("honorable kills changed: %s -> %s"):format(tostring(hks), tostring(n)))
            if n then hks = n end
            if more or not n then
                -- give the honor message a moment; it names the player
                C_Timer.After(0.5, function()
                    if GetTime() - honorAt > 1 then HS.Safe("graveyard", GY.CreditRecentDeath) end
                end)
            end
        elseif event == "PLAYER_DEAD" then
            local guess = GY.Killer()
            wipe(marks)
            -- the death recap fills in a moment after dying
            C_Timer.After(1, function()
                local k, why = GY.RecapKiller()
                if k then
                    Debug(("death recap: last hit by %s (%s)"):format(k.name, k.guid:match("^(%a+)") or "?"))
                    if k.player then
                        local e = HS.seen[k.guid]
                        HS.Safe("graveyard", GY.AddDeath, k.name, e and e.details)
                        return
                    elseif not k.pet then
                        return   -- a mob, a fall...: not a Horde player's kill
                    end
                else
                    Debug("death recap: " .. tostring(why))
                end
                -- no usable recap (or a pet): who was targeting me
                Debug("targeting guess: " .. (guess and guess.name or "nobody on you"))
                if guess then HS.Safe("graveyard", GY.AddDeath, guess.name, guess.info) end
            end)
        end
    end)
    hks = SessionHKs()

    -- /hs gy debug: say in chat what the game hands out, to see what works
    function GY.DebugToggle()
        GY.debug = not GY.debug
        HS.Print("graveyard debug " .. (GY.debug and "on" or "off"))
        if not GY.debug then return end
        local function has(v) return v and "|cff55ff55yes|r" or "|cffff5555no|r" end
        Debug("kill event (PARTY_KILL): " .. has(GY.hasPartyKill) .. ", death event: " .. has(GY.hasUnitDied))
        Debug("death recap API: " .. has((C_DeathRecap and C_DeathRecap.GetRecapEvents) or DeathRecap_GetEvents))
        Debug("honor kill counter: " .. has(SessionHKs()) .. " (" .. tostring(SessionHKs()) .. ")")
        Debug("honor message pattern: " .. (COMBATLOG_HONORGAIN and "from the game" or "English fallback"))
        local t = "target"
        if UnitExists(t) then
            local ok, d = pcall(UnitIsDeadOrGhost, t)
            Debug("target dead check: " .. (ok and (Usable(d) and tostring(d) or "hidden") or "error"))
        end
    end
end

----------------------------------------------------------------------
-- Test data: /hs test graveyard [level]
----------------------------------------------------------------------
local TEST_NAMES = { "Gorzak", "Zul", "Thrall", "Urkbash", "Mogra", "Kragg", "Tazzik", "Vexa", "Grubnak",
    "Shadowfang", "Lokar", "Drezz", "Nashka", "Brog", "Ziggi", "Torvak", "Hrask", "Mirra", "Gulzuk",
    "Ashka", "Rokhan", "Vol", "Taurok", "Sizzle", "Kezza", "Dronk", "Zalaz", "Morgul", "Jinzo", "Ugra",
    "Bloodhoof", "Grimtusk", "Narga", "Feyra", "Khazi", "Orvak", "Sulla", "Trazz", "Wekk", "Yazzo" }
local TEST_CLASSES = { "WARRIOR", "ROGUE", "HUNTER", "SHAMAN", "MAGE", "WARLOCK", "PRIEST", "DRUID" }
function GY.TestToggle(level)
    if GY.test and not level then
        GY.test = nil
        HS.Print("graveyard test data off")
    else
        level = math.max(1, math.min(MAX_LEVEL, tonumber(level) or 50))
        local graves, kills = {}, level * level
        local n = math.min(#TEST_NAMES, 4 + level)
        local r = 7
        local function rnd(m) r = (r * 1103515245 + 12345) % 2147483648 return r % m end
        for i = 1, n do
            local tag = TEST_CLASSES[rnd(#TEST_CLASSES) + 1]
            local k = rnd(math.max(2, math.floor(kills / n * 2))) + (i <= 3 and 20 or 0)
            graves[TEST_NAMES[i]] = { k = k, d = rnd(12), lv = 50 + rnd(11), classTag = tag,
                class = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[tag]) or tag,
                first = time() - 86400 * rnd(30), last = time() - 3600 * rnd(48), zone = "The Barrens" }
        end
        graves.Gorzak.k, graves.Gorzak.d = 2, 9   -- a nemesis
        GY.test = { graves = graves, kills = kills, deaths = 40 }
        HS.Print(("graveyard test data on: level %d (/hs test graveyard to turn off)"):format(level))
    end
    GY.Open(true)
    GY.Refresh()
end

local function Current()
    if GY.test then return GY.test.graves, GY.test.kills, GY.test.deaths end
    local db = GY.Data()
    if not db then return {}, 0, 0 end
    return db.graves, db.gyKills, db.gyDeaths
end

----------------------------------------------------------------------
-- The window (built the first time it opens)
----------------------------------------------------------------------
local win, scene, back, front, scroll, content, ui
local placed = {}     -- level -> texture (or list for effects)
local animated = {}   -- textures with frames or movement
local graveBtns = {}
local SORTS = { "Most fought", "Most kills", "Nemesis", "Newest", "A to Z" }

local function Sorter(mode)
    local function fights(e) return (e.k or 0) + (e.d or 0) end
    if mode == 2 then return function(a, b)
        if (a.e.k or 0) ~= (b.e.k or 0) then return (a.e.k or 0) > (b.e.k or 0) end return a.name < b.name end
    elseif mode == 3 then return function(a, b)
        local da, db_ = (a.e.d or 0) - (a.e.k or 0), (b.e.d or 0) - (b.e.k or 0)
        if da ~= db_ then return da > db_ end return a.name < b.name end
    elseif mode == 4 then return function(a, b)
        if (a.e.last or 0) ~= (b.e.last or 0) then return (a.e.last or 0) > (b.e.last or 0) end return a.name < b.name end
    elseif mode == 5 then return function(a, b) return a.name < b.name end
    end
    return function(a, b)
        if fights(a.e) ~= fights(b.e) then return fights(a.e) > fights(b.e) end return a.name < b.name end
end

-- the grave's look: by how often you fought
function GY.Tier(e)
    local f = (e.k or 0) + (e.d or 0)
    if f >= 30 then return "g_crypt" elseif f >= 15 then return "g_obelisk"
    elseif f >= 6 then return "g_head" elseif f >= 3 then return "g_small" end
    return "g_cross"
end

local CELL_W, CELL_H, COLS = 86, 88, 6
local GRAVE_X0, GRAVE_Y0, GRAVE_Y1 = 30, 100, 186   -- the grave field, art pixels

local function GraveButton(i)
    local b = graveBtns[i]
    if b then return b end
    b = CreateFrame("Button", nil, content)
    b:SetSize(CELL_W, CELL_H)
    b.mound = NewTex(b, "ARTWORK", 0)
    b.mound:SetSize(ART.sprites.mound.w * PX, ART.sprites.mound.h * PX)
    b.mound:SetPoint("BOTTOM", b, "BOTTOM", 0, 26)
    b.stone = NewTex(b, "ARTWORK", 1)
    b.ghost = NewTex(b, "OVERLAY", 2)
    b.ghost:SetSize(ART.sprites.nemesis.w * PX, ART.sprites.nemesis.h * PX)
    b.ghost.sprite = "nemesis"
    b.ghost:Hide()
    b.name = b:CreateFontString(nil, "OVERLAY")
    PixelFont(b.name, 10)
    b.name:SetPoint("BOTTOM", b, "BOTTOM", 0, 13)
    b.name:SetWidth(CELL_W - 2)
    b.name:SetWordWrap(false)
    b.count = b:CreateFontString(nil, "OVERLAY")
    PixelFont(b.count, 10)
    b.count:SetPoint("BOTTOM", b, "BOTTOM", 0, 1)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnEnter", function(self)
        local e = self.e
        if not e then return end
        self.hover = true
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local c = e.classTag and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.classTag]
        GameTooltip:AddLine(self.who, c and c.r or 1, c and c.g or 0.3, c and c.b or 0.25)
        local bits = {}
        if e.lv then bits[#bits + 1] = "Level " .. e.lv end
        if e.class then bits[#bits + 1] = e.class end
        if #bits > 0 then GameTooltip:AddLine(table.concat(bits, " "), 0.8, 0.8, 0.8) end
        GameTooltip:AddDoubleLine("You killed them", tostring(e.k or 0), 1, 1, 1, 0.33, 1, 0.33)
        GameTooltip:AddDoubleLine("They killed you", tostring(e.d or 0), 1, 1, 1, 1, 0.33, 0.33)
        if e.last then GameTooltip:AddDoubleLine("Last fight", date("%b %d %H:%M", e.last), 1, 1, 1, 0.8, 0.8, 0.8) end
        if e.zone then GameTooltip:AddDoubleLine("Where", e.zone, 1, 1, 1, 0.8, 0.8, 0.8) end
        if (e.d or 0) > (e.k or 0) then GameTooltip:AddLine("Nemesis: they won more often", 1, 0.3, 0.3) end
        if HS.IsKos and HS.IsKos(self.who) then GameTooltip:AddLine("On your blacklist", 1, 0.25, 0.25) end
        GameTooltip:AddLine("Right-click: blacklist note", 0.5, 0.5, 0.5)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.hover = false GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" and self.who and HS.BLAskNote and not GY.test then HS.BLAskNote(self.who) end
    end)
    graveBtns[i] = b
    return b
end

local function Layout()
    if not win then return end
    local graves = Current()
    local list = {}
    for name, e in pairs(graves) do list[#list + 1] = { name = name, e = e } end
    table.sort(list, Sorter(ui.sort))
    local shown = math.min(#list, 300)
    local seenBefore = GY.openedAt or 0
    for i = 1, shown do
        local it, b = list[i], GraveButton(i)
        local e = it.e
        b.e, b.who = e, it.name
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", content, "TOPLEFT", col * CELL_W, -row * CELL_H)
        local tier = GY.Tier(e)
        local s = ART.sprites[tier]
        b.stone:SetSize(s.w * PX, s.h * PX)
        SetFrame(b.stone, tier, 1)
        b.stone:ClearAllPoints()
        b.stone:SetPoint("BOTTOM", b, "BOTTOM", 0, 30)
        local fresh = (e.last or 0) > time() - 3600
        SetFrame(b.mound, fresh and "mound_fresh" or "mound", 1)
        local nemesis = (e.d or 0) > (e.k or 0)
        b.ghost:SetShown(nemesis)
        b.ghostY = 30 + s.h * PX - 4
        b.ghost:ClearAllPoints()
        b.ghost:SetPoint("BOTTOM", b, "BOTTOM", 10, b.ghostY)
        local c = e.classTag and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.classTag]
        b.name:SetText((c and Hex(c.r, c.g, c.b) or "|cffff5040") .. it.name .. "|r")
        b.count:SetText(Counts(e))
        -- graves new since the window was last open rise out of the ground
        b.rise = ((e.first or 0) > seenBefore and seenBefore > 0) and 0 or nil
        b:Show()
    end
    for i = shown + 1, #graveBtns do graveBtns[i]:Hide() end
    local rows = math.max(1, math.ceil(shown / COLS))
    content:SetHeight(rows * CELL_H)
    ui.empty:SetShown(shown == 0)
    ui.more:SetText(#list > shown and ("+%d more"):format(#list - shown) or "")
end

local function AddAnimated(t, kind, x, y, extra)
    t.kind, t.ax, t.ay = kind, x, y
    t.phase = (#animated * 1.7) % 6.28
    if extra then for k, v in pairs(extra) do t[k] = v end end
    animated[#animated + 1] = t
end

-- build the decorations for every level reached (keeps the ones built)
local function Decorate(level)
    for l = 1, level do
        if not placed[l] then
            local u = UNLOCKS[l]
            local kind, x, y, layer = u[1], u[2], u[3], u[4]
            local made = {}
            if kind == "fireflies" then
                for k = 1, 5 do
                    local t = Sprite(front, nil, "firefly", 0, 0, "OVERLAY", 3)
                    AddAnimated(t, "firefly", 20 + ((l * 37 + k * 61) % 280), 110 + ((l * 13 + k * 29) % 80),
                        { speed = 0.3 + (k % 3) * 0.15 })
                    made[#made + 1] = t
                end
            elseif kind == "fog" then
                local s = ART.sprites.fog
                for k = 0, 4 do
                    local t = Sprite(back, nil, "fog", 0, 0, "OVERLAY", l == 41 and 1 or 2)
                    AddAnimated(t, "fog", k * s.w, l == 41 and 100 or 108, { speed = l == 41 and 3 or -2, tile = s.w })
                    t:SetAlpha(l == 41 and 0.9 or 0.7)
                    made[#made + 1] = t
                end
            elseif kind == "shooting" then
                local t = Sprite(back, nil, "shooting", 0, 0, "ARTWORK", 0)
                AddAnimated(t, "shooting", 0, 0, { every = l == 58 and 11 or 7 })
                t:Hide()
                made[1] = t
            elseif kind == "bloodmoon" then
                SetFrame(ui.moon, "bloodmoon", 1)
                ui.moonGlow:SetVertexColor(1, 0.3, 0.25)
                made[1] = ui.moon
            else
                local t
                if layer == "fx" then
                    t = Sprite(kind == "bat" and back or front, nil, kind, 0, 0, "OVERLAY", 1)
                elseif layer == "front" or layer == "side" then
                    t = Sprite(front, front, kind, x, y, "ARTWORK", 0)
                elseif layer == "sky" then
                    t = Sprite(scene, scene, kind, x, y, "BACKGROUND", -5)
                elseif layer == "far" then
                    t = Sprite(scene, scene, kind, x, y, "BORDER", 0)
                else
                    t = Sprite(scene, scene, kind, x, y, "ARTWORK", kind == "fence" and 0 or 1)
                end
                if layer == "fx" then
                    AddAnimated(t, kind, x, y)
                elseif ANIM[kind] or kind == "crow" or kind == "star" or kind == "star_big" then
                    AddAnimated(t, kind, x, y)
                end
                made[1] = t
            end
            placed[l] = made
        end
    end
end

local function Header()
    local graves, kills, deaths = Current()
    local n = 0
    for _ in pairs(graves) do n = n + 1 end
    local level = GY.Level(kills)
    ui.level:SetText(tostring(level))
    ui.stats:SetText(("%d graves   |cff55ff55%d kills|r   |cffff5555%d deaths|r"):format(n, kills, deaths))
    local segs = #ui.segs
    if level >= MAX_LEVEL then
        ui.progress:SetText("Max level reached")
        for i = 1, segs do ui.segs[i]:SetColorTexture(0.85, 0.2, 0.15) end
        ui.next:SetText("Every decoration unlocked")
    else
        local lo, hi = GY.KillsFor(level), GY.KillsFor(level + 1)
        if level == 1 then lo = 0 end
        local frac = (kills - lo) / (hi - lo)
        local lit = math.floor(frac * segs + 1e-6)
        for i = 1, segs do
            if i <= lit then ui.segs[i]:SetColorTexture(0.95, 0.75, 0.2)
            else ui.segs[i]:SetColorTexture(0.18, 0.16, 0.24) end
        end
        ui.progress:SetText(("%d / %d kills to level %d"):format(kills, hi, level + 1))
        ui.next:SetText("Next: |cffffd060" .. UNLOCKS[level + 1][5] .. "|r")
    end
    ui.test:SetShown(GY.test ~= nil)
    ui.sortBtn.text:SetText(SORTS[ui.sort])
    Decorate(level)
    -- decorations above the current level (after test mode) hide again
    for l, made in pairs(placed) do
        for _, t in ipairs(made) do
            if t ~= ui.moon then t:SetShown(l <= level and (t.kind ~= "shooting")) end
        end
    end
    if level < MAX_LEVEL then
        SetFrame(ui.moon, "moon", 1)
        ui.moonGlow:SetVertexColor(1, 1, 1)
    else
        SetFrame(ui.moon, "bloodmoon", 1)
        ui.moonGlow:SetVertexColor(1, 0.3, 0.25)
    end
    GY.shownLevel = level
end

local function Animate(self, elapsed)
    local t = GetTime()
    for _, a in ipairs(animated) do
        if a:IsShown() or a.kind == "shooting" then
            local kind, ph = a.kind, a.phase
            local an = ANIM[kind]
            local frames = #ART.sprites[a.sprite]
            if an and frames > 1 then
                local f
                if kind == "pumpkin" or kind == "lantern" then
                    f = (math.sin(t * 7 + ph) + math.sin(t * 2.3 + ph * 2) > 1.2) and 2 or 1   -- flicker
                elseif kind == "chapel" then
                    f = (math.sin(t * 0.8 + ph) > 0.3) and 2 or 1
                else
                    f = math.floor(t / an[1] + ph) % frames + 1
                end
                if f ~= a.frame then a.frame = f SetFrame(a, a.sprite, f) end
            end
            if kind == "crow" then
                local cyc = (t + ph * 3) % 6
                local f = cyc > 5.6 and 2 or (cyc > 3 and cyc < 4.2) and 3 or 1
                if f ~= a.frame then a.frame = f SetFrame(a, "crow", f) end
            elseif kind == "star" or kind == "star_big" then
                a:SetAlpha(0.55 + 0.45 * math.sin(t * 2.1 + ph * 3))
            elseif kind == "bat" then
                Place(a, back, a.ax + math.cos(t * 0.6 + ph) * 28, a.ay + math.sin(t * 1.2 + ph) * 8)
            elseif kind == "wisp" then
                Place(a, front, a.ax + math.sin(t * 0.5 + ph) * 22, a.ay + math.sin(t * 0.9 + ph * 2) * 10)
                a:SetAlpha(0.65 + 0.35 * math.sin(t * 3 + ph))
            elseif kind == "ghost" then
                Place(a, front, a.ax + math.sin(t * 0.25 + ph) * 30, a.ay + math.sin(t * 1.6 + ph) * 3)
                a:SetAlpha(0.55 + 0.25 * math.sin(t * 0.7 + ph))
            elseif kind == "firefly" then
                local s = a.speed
                Place(a, front, a.ax + math.sin(t * s + ph) * 18 + math.sin(t * s * 2.7) * 6,
                    a.ay + math.cos(t * s * 1.3 + ph) * 10)
                a:SetAlpha(math.max(0, math.sin(t * 2 + ph * 5)))
            elseif kind == "fog" then
                local x = (a.ax + t * a.speed) % (a.tile * 5) - a.tile
                Place(a, back, x + a.tile / 2, a.ay)
            elseif kind == "shooting" then
                local c = (t + ph) % a.every
                if c < 1 and GY.shownLevel and GY.shownLevel >= 58 then
                    a:Show()
                    Place(a, back, 60 + c * 160 + (math.floor((t + ph) / a.every) * 53) % 120, 10 + c * 30)
                    a:SetAlpha(1 - c)
                else
                    a:Hide()
                end
            end
        end
    end
    -- the moon's glow breathes
    ui.moonGlow:SetAlpha(0.55 + 0.2 * math.sin(t * 0.9))
    -- graves: nemesis ghosts bob, hovered graves lift, new graves rise
    for _, b in ipairs(graveBtns) do
        if b:IsShown() then
            if b.ghost:IsShown() then
                b.ghost:SetPoint("BOTTOM", b, "BOTTOM", 10, b.ghostY + math.floor(math.sin(t * 2 + b.ghostY) * 2) * PX)
                local f = math.floor(t / 0.4) % 2 + 1
                if f ~= b.ghost.frame then b.ghost.frame = f SetFrame(b.ghost, "nemesis", f) end
            end
            local dy = 0
            if b.rise then
                b.rise = b.rise + elapsed
                local p = math.min(1, b.rise / 0.8)
                dy = -math.floor((1 - p) * 14) * PX
                b.stone:SetAlpha(p)
                if p >= 1 then b.rise = nil end
            elseif b.hover then
                dy = PX
            end
            if dy ~= b.dy then
                b.dy = dy
                b.stone:SetPoint("BOTTOM", b, "BOTTOM", 0, 30 + dy)
            end
        end
    end
    -- level badge shimmer
    ui.star:SetAlpha(0.85 + 0.15 * math.sin(t * 3))
end

local function Build()
    win = CreateFrame("Frame", "HordeSenseGraveyard", UIParent)
    GY.frame = win
    win:SetSize(SW * PX + EDGE * 2, SH * PX + HEAD + EDGE * 2)
    win:SetPoint("CENTER")
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    win:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "HordeSenseGraveyard") end   -- Esc closes it
    ui = { sort = 1 }
    GY.ui = ui

    -- a chunky pixel frame: dark outline, light bevel, dark panel
    local function Box(parent, inset, r, g, b, layer, sub)
        local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        t:SetPoint("TOPLEFT", inset, -inset)
        t:SetPoint("BOTTOMRIGHT", -inset, inset)
        t:SetColorTexture(r, g, b, 1)
        return t
    end
    Box(win, 0, 0.05, 0.04, 0.08, "BACKGROUND", -8)
    Box(win, PX, 0.42, 0.36, 0.52, "BACKGROUND", -7)
    Box(win, PX * 2, 0.16, 0.13, 0.22, "BACKGROUND", -6)
    Box(win, PX * 3, 0.1, 0.08, 0.14, "BACKGROUND", -5)

    -- header
    local badge2 = win:CreateTexture(nil, "ARTWORK", nil, -2)
    badge2:SetSize(44, 44)
    badge2:SetPoint("TOPLEFT", EDGE + 8, -EDGE - 8)
    badge2:SetColorTexture(0.95, 0.75, 0.2, 1)
    ui.star = badge2
    local badge = win:CreateTexture(nil, "ARTWORK", nil, -1)
    badge:SetSize(40, 40)
    badge:SetPoint("CENTER", badge2, "CENTER")
    badge:SetColorTexture(0.32, 0.2, 0.05, 1)
    ui.level = win:CreateFontString(nil, "OVERLAY")
    PixelFont(ui.level, 18)
    ui.level:SetPoint("CENTER", badge, "CENTER", 0, 3)
    ui.level:SetTextColor(1, 0.86, 0.35)
    local lvTag = win:CreateFontString(nil, "OVERLAY")
    PixelFont(lvTag, 8)
    lvTag:SetPoint("BOTTOM", badge, "BOTTOM", 0, 3)
    lvTag:SetText("LEVEL")
    lvTag:SetTextColor(0.95, 0.75, 0.3)

    local title = win:CreateFontString(nil, "OVERLAY")
    PixelFont(title, 18)
    title:SetPoint("TOPLEFT", badge, "TOPRIGHT", 12, 0)
    title:SetText("GRAVEYARD")
    title:SetTextColor(0.85, 0.82, 1)
    ui.test = win:CreateFontString(nil, "OVERLAY")
    PixelFont(ui.test, 10)
    ui.test:SetPoint("LEFT", title, "RIGHT", 8, 0)
    ui.test:SetText("|cffff8040TEST DATA|r")
    ui.stats = win:CreateFontString(nil, "OVERLAY")
    PixelFont(ui.stats, 10)
    ui.stats:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    ui.stats:SetTextColor(0.85, 0.85, 0.9)

    -- progress to the next level: 20 pixel segments
    ui.segs = {}
    for i = 1, 20 do
        local s = win:CreateTexture(nil, "ARTWORK")
        s:SetSize(10, 8)
        s:SetPoint("TOPLEFT", ui.stats, "BOTTOMLEFT", (i - 1) * 12, -8)
        ui.segs[i] = s
    end
    local segBack = win:CreateTexture(nil, "BORDER")
    segBack:SetPoint("TOPLEFT", ui.segs[1], "TOPLEFT", -2, 2)
    segBack:SetPoint("BOTTOMRIGHT", ui.segs[20], "BOTTOMRIGHT", 2, -2)
    segBack:SetColorTexture(0.04, 0.03, 0.06, 1)
    ui.progress = win:CreateFontString(nil, "OVERLAY")
    PixelFont(ui.progress, 10)
    ui.progress:SetPoint("LEFT", ui.segs[20], "RIGHT", 10, 0)
    ui.progress:SetTextColor(1, 0.85, 0.4)
    ui.next = win:CreateFontString(nil, "OVERLAY")
    PixelFont(ui.next, 10)
    ui.next:SetPoint("TOPRIGHT", win, "TOPRIGHT", -EDGE - 10, -EDGE - 34)
    ui.next:SetJustifyH("RIGHT")
    ui.next:SetTextColor(0.8, 0.8, 0.85)

    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() win:Hide() end)

    local sortBtn = CreateFrame("Button", nil, win)
    ui.sortBtn = sortBtn
    sortBtn:SetSize(110, 18)
    sortBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -EDGE - 34, -EDGE - 8)
    local sb = sortBtn:CreateTexture(nil, "BACKGROUND")
    sb:SetAllPoints()
    sb:SetColorTexture(0.05, 0.04, 0.08, 1)
    local sb2 = sortBtn:CreateTexture(nil, "BORDER")
    sb2:SetPoint("TOPLEFT", 2, -2)
    sb2:SetPoint("BOTTOMRIGHT", -2, 2)
    sb2:SetColorTexture(0.25, 0.2, 0.34, 1)
    sortBtn.hl = sortBtn:CreateTexture(nil, "HIGHLIGHT")
    sortBtn.hl:SetAllPoints(sb2)
    sortBtn.hl:SetColorTexture(1, 1, 1, 0.12)
    sortBtn.text = sortBtn:CreateFontString(nil, "OVERLAY")
    PixelFont(sortBtn.text, 10)
    sortBtn.text:SetPoint("CENTER")
    sortBtn:SetScript("OnClick", function()
        ui.sort = ui.sort % #SORTS + 1
        sortBtn.text:SetText(SORTS[ui.sort])
        Layout()
    end)
    local sortLabel = win:CreateFontString(nil, "OVERLAY")
    PixelFont(sortLabel, 10)
    sortLabel:SetPoint("RIGHT", sortBtn, "LEFT", -6, 0)
    sortLabel:SetText("Sort:")
    sortLabel:SetTextColor(0.7, 0.7, 0.75)

    -- the scene
    scene = CreateFrame("Frame", nil, win)
    scene:SetSize(SW * PX, SH * PX)
    scene:SetPoint("TOPLEFT", EDGE, -HEAD - EDGE)
    if scene.SetClipsChildren then scene:SetClipsChildren(true) end
    local bg = NewTex(scene, "BACKGROUND", -8)
    bg:SetAllPoints()
    local n = ART.size
    bg:SetTexCoord(ART.bg[1] / n, (ART.bg[1] + ART.bg[3]) / n, ART.bg[2] / n, (ART.bg[2] + ART.bg[4]) / n)
    ui.moonGlow = Sprite(scene, scene, "glow", 262, 46, "BACKGROUND", -7)
    ui.moonGlow:SetSize(ART.sprites.glow.w * PX * 2, ART.sprites.glow.h * PX * 2)
    ui.moonGlow:ClearAllPoints()
    ui.moonGlow:SetPoint("CENTER", scene, "TOPLEFT", 262 * PX, -21 * PX)
    ui.moon = Sprite(scene, scene, "moon", 262, 32, "BACKGROUND", -6)
    -- a few faint stars from the start
    for i, p in ipairs({ { 20, 12 }, { 64, 30 }, { 104, 8 }, { 142, 26 }, { 186, 36 }, { 214, 8 }, { 300, 30 }, { 236, 52 } }) do
        local t = Sprite(scene, scene, "star", p[1], p[2], "BACKGROUND", -5)
        AddAnimated(t, "star", p[1], p[2])
    end

    back = CreateFrame("Frame", nil, scene)       -- bats, fog, shooting stars
    back:SetAllPoints()
    back:SetFrameLevel(scene:GetFrameLevel() + 1)

    scroll = CreateFrame("ScrollFrame", nil, scene)
    scroll:SetPoint("TOPLEFT", scene, "TOPLEFT", GRAVE_X0 * PX, -GRAVE_Y0 * PX)
    scroll:SetSize((SW - GRAVE_X0 * 2) * PX, (GRAVE_Y1 - GRAVE_Y0) * PX)
    scroll:SetFrameLevel(scene:GetFrameLevel() + 3)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(COLS * CELL_W, CELL_H)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        local v = math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * CELL_H / 2))
        self:SetVerticalScroll(v)
    end)
    ui.empty = scene:CreateFontString(nil, "OVERLAY")
    PixelFont(ui.empty, 12)
    ui.empty:SetPoint("CENTER", scene, "TOPLEFT", SW * PX / 2, -140 * PX)
    ui.empty:SetWidth(380)
    ui.empty:SetText("No graves yet.\nKill a Horde player (or be killed by one) and they get a grave here.")
    ui.empty:SetTextColor(0.75, 0.75, 0.85)
    ui.more = scene:CreateFontString(nil, "OVERLAY")
    PixelFont(ui.more, 10)
    ui.more:SetPoint("BOTTOMRIGHT", scene, "BOTTOMRIGHT", -6, 4)

    front = CreateFrame("Frame", nil, scene)      -- edges, bottom row, wisps, ghosts
    front:SetAllPoints()
    front:SetFrameLevel(scene:GetFrameLevel() + 6)
    front:EnableMouse(false)

    win:SetScript("OnUpdate", Animate)
    win:SetScript("OnHide", function()
        GY.openedAt = time()
        local db = DB()
        if db then db.gyOpenedAt = GY.openedAt end
    end)
end

function GY.Refresh()
    if not win or not win:IsShown() then return end
    Header()
    Layout()
end

function GY.Open(keep)
    if not win then
        Build()
        local db = DB()
        GY.openedAt = db and db.gyOpenedAt or 0
    end
    if win:IsShown() and not keep then win:Hide() return end
    win:Show()
    Header()
    Layout()
end
HS.OpenGraveyard = GY.Open

----------------------------------------------------------------------
-- Level up: a chat line, a sound and a small banner
----------------------------------------------------------------------
function GY.LevelUp(level)
    local u = UNLOCKS[level]
    Say(("graveyard reached |cffffd060level %d|r: %s added"):format(level, u and u[5] or "?"))
    PlaySound(888, "Master")   -- level up
    if not GY.toast then
        local t = CreateFrame("Frame", nil, UIParent)
        GY.toast = t
        t:SetSize(320, 46)
        t:SetPoint("TOP", UIParent, "TOP", 0, -140)
        t:SetFrameStrata("HIGH")
        local b = t:CreateTexture(nil, "BACKGROUND")
        b:SetAllPoints()
        b:SetColorTexture(0.05, 0.04, 0.08, 0.9)
        local e = t:CreateTexture(nil, "BORDER")
        e:SetPoint("TOPLEFT", 2, -2)
        e:SetPoint("BOTTOMRIGHT", -2, 2)
        e:SetColorTexture(0.16, 0.12, 0.22, 0.95)
        t.text = t:CreateFontString(nil, "OVERLAY")
        PixelFont(t.text, 12)
        t.text:SetPoint("CENTER")
        t:SetScript("OnUpdate", function(self)
            local a = GetTime() - self.at
            if a > 5 then self:Hide() return end
            self:SetAlpha(a < 0.3 and a / 0.3 or (a > 4 and 5 - a) or 1)
        end)
        t:EnableMouse(true)
        t:SetScript("OnMouseUp", function() GY.Open(true) end)
    end
    local t = GY.toast
    t.text:SetText(("|cffffd060Graveyard level %d|r\n%s"):format(level, u and u[5] or ""))
    t.at = GetTime()
    t:SetAlpha(0)
    t:Show()
end
