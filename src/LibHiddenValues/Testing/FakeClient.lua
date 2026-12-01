-- Testing/FakeClient.lua: the real LibHiddenValues running on a fake client, for the library's own suite and for any
-- consumer's tests. Not in the TOC: the game never loads it. Stock Lua 5.1, no dependency.
--
--   local Fake = dofile("libs/LibHiddenValues/Testing/FakeClient.lua")  -- fresh client, library loaded, not logged in
--   local W = Fake.world
--   W.unit.target = { health = 1.0 }        -- fractions 0-1, as the client has them
--   dofile("MyAddon.lua")                    -- calls LibStub("LibHiddenValues-1.0"):Watch(...) as in the game
--   Fake.login()                             -- PLAYER_LOGIN, then frames until the self-test has finished
--   W.unit.target.health = 0.19
--   Fake.tick(2)
--   Fake.restore()                           -- puts back every global this file set
--
-- Surface: Fake.world (W.unit[token] = { health, power = { [Enum.PowerType] = fraction }, max = { [Enum.PowerType] =
-- points }, powerType, dead }; W.secret: reads return secrets, true by default, as under the map lockdown; W.combat
-- does the same (false is a hypothetical for health: the live client's reads secret out of combat too, and the
-- self-test fails on a plain one: turn it off after Fake.login()); W.secretBool: UnitIsDead returns a secret; W.maxSecret: UnitPowerMax returns a secret and
-- C_Secrets.ShouldUnitPowerMaxBeSecret says so; W.locale: GetLocale, "enUS" by default), Fake.tick(n), Fake.event(name,
-- ...), Fake.advance(seconds), Fake.set(knob, value), Fake.login(), Fake.restore(), Fake.printed (every print call: the
-- library makes none). Knobs: "closed" (bars fed a secret stop firing: the leak is closed), "lag" n (firings arrive n
-- frames late), "secretlag" n (a fill set from a secret fires n frames later still), "drop" n (every nth firing is
-- lost), "stagger" n (every nth firing queued arrives one frame later than the rest: one change's firings split over
-- two frames), "jitter" n (each firing 0 to n frames later still, drawn per firing from a generator seeded by "seed",
-- 1 to 2^31 - 2: repeatable), "snap" "left"|"right"|"nearest" (how a Step curve picks its point), "maxpoints" n
-- (curve size limit), "refuse" name (that global function raises). The Cooldown Manager (the aura kind's source): W.cdm, W.aura,
-- Fake.setAura, Fake.cdmLayout, Fake.cdmEnable, Fake.viewers, Fake.touched, Fake.hooks; see the comment above its
-- viewers. W.cdm.unlearned ({ [cooldownID] = true }: no item, left out of the learned set); W.classID (11 by
-- default; the spec is 1). Plates: Fake.plate(tok, unitTable) puts a unit on a nameplate token and fires
-- NAME_PLATE_UNIT_ADDED; Fake.plate(tok, nil) fires NAME_PLATE_UNIT_REMOVED (the token still names the unit during the
-- event, then not). UnitIsUnit: two tokens of one unit table are one unit; W.secretIsUnit makes its answer a secret.
-- Casts: W.unit[token].cast = { notInterruptible =, channel =, start =, dur = } answers UnitCastingInfo /
-- UnitChannelInfo (secret fields while reads are, castBarID plain) and UnitCastingDuration / UnitChannelDuration (a
-- plain object, W.secretDuration a secret one; its EvaluateRemainingDuration secret while reads are);
-- Fake.cast(tok, notInt, channel[, seconds]) starts one with its START event, Fake.cast(tok, nil[, nil, how]) ends it
-- with its STOP (how "INTERRUPTED", "FAILED"), Fake.delay(tok, seconds) pushes it back (DELAYED, CHANNEL_UPDATE).
-- C_CurveUtil.EvaluateColorValueFromBoolean clamps to 0-1 and rounds to 8 bits, a secret in giving a secret out.
-- loadfile(path)({ before = fn, noLoad = true }): fn runs after the fake globals exist and before the library loads.
--
-- Fidelity limits: no taint model; a secret is a table, so only arithmetic, ordering, concatenation, tostring, length,
-- indexing and calls on it raise (equality, truthiness and use as a table key do not); a firing runs after every
-- OnUpdate of its frame (the self-test's measured "lag 0"), a secret one too by default, though in game a prime's
-- secret live push fired a frame later (LHVProbe 2026-11-20; steady-state secret timing unmeasured): "secretlag" 1
-- models that; 60 frames per second; debugprofilestop is os.clock; a frame's first layout fires its OnSizeChanged
-- once; the Cooldown Manager is a sketch of the client's (its fields, hooks and event fan-out as the probes and the
-- client's code show them, not its layout rules). It tests a consumer's logic against the library's contract, not the
-- game.
local opts = ... or {}
local here = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./"
local root = here .. "../"

local Fake = { frames = {}, errors = {}, printed = {} }
local W = {
    unit = {
        player = {
            health = 1.0,
            power = { [0] = 1.0, [3] = 1.0 },
            max = { [0] = 2000, [1] = 100, [3] = 100 },
            powerType = 0,
        },
    },
    secret = true,
}
W.cdm = { enabled = true, available = true, catalogue = {}, bar = {}, icon = {}, essential = {}, utility = {} }
W.aura = { player = {}, target = {} }
Fake.world = W
local K = { lag = 0, secretlag = 0, drop = 0, stagger = 0, jitter = 0, seed = 1, snap = "left", maxpoints = 1000 }
local clock, tickNo, loggedIn, fireCount = 1000, 0, false, 0
local saved, installed = {}, {}

local function install(name, value)
    if not installed[name] then
        installed[name] = true
        saved[name] = rawget(_G, name)
    end
    rawset(_G, name, value)
end

-- Secrets: one wrapper per plain value (memoised, so steady reads allocate nothing).
local SECRET = setmetatable({}, { __mode = "k" })
local wrapOf = {}
local function boom()
    error("operation on a secret value", 2)
end
local smt = {
    __add = boom,
    __sub = boom,
    __mul = boom,
    __div = boom,
    __mod = boom,
    __pow = boom,
    __unm = boom,
    __lt = boom,
    __le = boom,
    __concat = boom,
    __len = boom,
    __call = boom,
    __tostring = boom,
    __index = boom,
    __newindex = boom,
}
local function secret(v)
    local w = wrapOf[v]
    if not w then
        w = setmetatable({}, smt)
        SECRET[w] = v == nil and false or v
        wrapOf[v] = w
    end
    return w
end
local function isSecret(v)
    return type(v) == "table" and SECRET[v] ~= nil
end
local function unwrap(v)
    if isSecret(v) then
        return SECRET[v]
    end
    return v
end
local function hidden()
    return W.secret or W.combat
end

-- Curves
local function curveEval(c, x)
    local pts = c.pts
    if K.snap == "right" then
        for i = 1, #pts do
            if pts[i][1] >= x then
                return pts[i][2]
            end
        end
        return pts[#pts][2]
    elseif K.snap == "nearest" then
        local best, bd
        for i = 1, #pts do
            local d = math.abs(pts[i][1] - x)
            if not bd or d < bd then
                best, bd = pts[i][2], d
            end
        end
        return best
    end
    local y
    for i = 1, #pts do
        if x >= pts[i][1] then
            y = pts[i][2]
        end
    end
    return y or pts[1][2]
end
local Curve = {}
Curve.__index = Curve
function Curve:SetType(t)
    self.t = t
end
function Curve:AddPoint(x, y)
    if #self.pts >= K.maxpoints then
        error("too many curve points")
    end
    local pts = self.pts
    pts[#pts + 1] = { x, y }
    if #pts > 1 and x < pts[#pts - 1][1] then -- points added in order need no sort
        table.sort(pts, function(a, b)
            return a[1] < b[1]
        end)
    end
end
function Curve:GetPointCount()
    return #self.pts
end
function Curve:Evaluate(x)
    if isSecret(x) then
        error("a curve refuses a secret from addon code")
    end
    return curveEval(self, x)
end

local function through(x, curve)
    if x == nil then
        return nil
    end
    if curve then
        x = curveEval(curve, x)
    end
    if hidden() then
        return secret(x)
    end
    return x
end

-- Frames: a StatusBar's fill change queues the OnSizeChanged of each frame anchored to its fill texture.
local qClip, qDue, qN, qCount = {}, {}, 0, 0
local function queue(clip, extra)
    qN, qCount = qN + 1, qCount + 1
    local late = (K.stagger > 0 and qCount % K.stagger == 0) and 1 or 0
    if K.jitter > 0 then -- each firing 0..jitter frames later still: Park-Miller, exact in doubles (product < 2^46)
        K.seed = K.seed * 16807 % 2147483647
        late = late + math.floor(K.seed / 65536) % (K.jitter + 1)
    end
    qClip[qN], qDue[qN] = clip, tickNo + K.lag + (extra or 0) + late
end
local Frame = {}
Frame.__index = Frame
local function noop() end
for _, m in ipairs({
    "SetSize",
    "SetWidth",
    "SetHeight",
    "ClearAllPoints",
    "EnableMouse",
    "SetFrameStrata",
    "SetStatusBarTexture",
    "SetClipsChildren",
    "SetMovable",
    "RegisterForDrag",
    "SetMultiLine",
    "SetAutoFocus",
    "SetFontObject",
    "SetScrollChild",
    "SetFocus",
    "HighlightText",
    "ClearFocus",
    "StartMoving",
    "StopMovingOrSizing",
}) do
    Frame[m] = noop
end
function Frame:SetAlpha(a)
    self.alpha = a
end
function Frame:GetAlpha()
    return self.alpha or 1
end
function Frame:Show()
    self.shown = true
end
function Frame:Hide()
    self.shown = false
end
function Frame:IsShown()
    return self.shown
end
function Frame:SetShown(on)
    self.shown = on and true or false
end
function Frame:IsVisible()
    return self.shown and (self.parent == nil or self.parent:IsVisible())
end
function Frame:SetText(s)
    self.text = s
end
function Frame:SetScript(s, fn)
    self.scripts[s] = fn
end
function Frame:GetScript(s)
    return self.scripts[s]
end
function Frame:HookScript(s, fn)
    error("HookScript: the library must not hook (" .. s .. ")")
end
function Frame:RegisterEvent(e)
    self.events[e] = true
end
function Frame:RegisterUnitEvent(e, ...)
    local units = {}
    for i = 1, select("#", ...) do
        units[select(i, ...)] = true
    end
    self.events[e] = units
end
function Frame:UnregisterEvent(e)
    self.events[e] = nil
end
function Frame:UnregisterAllEvents()
    self.events = {}
end
function Frame:GetStatusBarTexture()
    self.tex = self.tex or { bar = self }
    return self.tex
end
function Frame:SetPoint(p, rel)
    if p == "BOTTOMRIGHT" and type(rel) == "table" and rel.bar then
        local deps = rel.bar.deps
        deps[#deps + 1] = self
        queue(self) -- the first layout
    end
end
function Frame:SetMinMaxValues(a, b)
    self.min, self.max = unwrap(a), unwrap(b)
end
function Frame:SetValue(v)
    local s = isSecret(v)
    v = unwrap(v)
    local r = self.max - self.min
    local fr = r > 0 and math.max(0, math.min(1, (v - self.min) / r)) or 0
    if fr ~= self.fr then
        self.fr = fr
        if not (s and K.closed) then
            for i = 1, #self.deps do
                queue(self.deps[i], s and K.secretlag or 0)
            end
        end
    end
end

local function CreateFrame(kind, name, parent)
    local f = setmetatable({ kind = kind, scripts = {}, events = {}, deps = {}, min = 0, max = 1, shown = true }, Frame)
    f.parent = parent
    if name then
        install(name, f)
    end
    Fake.frames[#Fake.frames + 1] = f
    return f
end

-- Globals
local PT = { Mana = 0, Rage = 1, Focus = 2, Energy = 3 }
install("Enum", {
    LuaCurveType = { Linear = 0, Step = 1 },
    PowerType = PT,
    CooldownViewerCategory = { Essential = 0, Utility = 1, TrackedBuff = 2, TrackedBar = 3 },
})
install("issecretvalue", isSecret)
-- A color component as the client gives it: clamped to 0-1 and 8-bit (LHVProbe 0.10.0: false -> 0.50196 for 0.5).
local function colorValue(v)
    return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) / 255
end
install("C_CurveUtil", {
    CreateCurve = function()
        return setmetatable({ pts = {} }, Curve)
    end,
    EvaluateColorValueFromBoolean = function(b, ifTrue, ifFalse)
        if isSecret(b) then
            return secret(colorValue(SECRET[b] and ifTrue or ifFalse))
        end
        if type(b) ~= "boolean" then
            error("EvaluateColorValueFromBoolean: a boolean expected")
        end
        return colorValue(b and ifTrue or ifFalse)
    end,
})
install("CreateFrame", CreateFrame)
install("GetTime", function()
    return clock
end)
install("debugprofilestop", function()
    return os.clock() * 1000
end)
install("IsLoggedIn", function()
    return loggedIn
end)
install("geterrorhandler", function()
    return function(err)
        Fake.errors[#Fake.errors + 1] = err
    end
end)
install("print", function(...)
    local t = {}
    for i = 1, select("#", ...) do
        t[i] = tostring(select(i, ...))
    end
    Fake.printed[#Fake.printed + 1] = table.concat(t, " ")
end)
install("GetLocale", function()
    return W.locale or "enUS"
end)
install("SlashCmdList", {})
install("UIParent", CreateFrame("Frame"))
install("LibStub", nil) -- each fake client gets its own LibStub and library
install("UnitHealthPercent", function(unit, predicted, curve)
    local u = W.unit[unit]
    if not u then
        return nil
    end
    return through(u.health, curve)
end)
install("UnitPowerPercent", function(unit, pt, unmodified, curve)
    local u = W.unit[unit]
    if not u then
        return nil
    end
    return through(u.power and u.power[pt or u.powerType] or 0, curve)
end)
install("UnitPowerMax", function(unit, pt)
    local u = W.unit[unit]
    local m = u and u.max and u.max[pt or u.powerType] or 0
    if W.maxSecret then
        return secret(m)
    end
    return m
end)
install("C_Secrets", {
    ShouldUnitPowerMaxBeSecret = function()
        return W.maxSecret and true or false
    end,
})
install("UnitPowerType", function(unit)
    local u = W.unit[unit]
    return u and u.powerType or 0
end)
install("UnitExists", function(unit)
    return W.unit[unit] ~= nil
end)
install("UnitIsUnit", function(a, b)
    local u = W.unit[a]
    local same = u ~= nil and u == W.unit[b]
    if W.secretIsUnit then
        return secret(same)
    end
    return same
end)
install("UnitIsDead", function(unit)
    local u = W.unit[unit]
    local d = u and u.dead or false
    if W.secretBool then
        return secret(d)
    end
    return d
end)
-- Casts: W.unit[token].cast = { notInterruptible = bool, channel = bool }. Every field is secret while reads are but
-- castBarID (plain, as LHVProbe 0.10.0 measured on the target under the lockdown); nothing when no cast.
local function f(v)
    if hidden() then
        return secret(v)
    end
    return v
end
local function castRead(unit, channel)
    local u = W.unit[unit]
    local c = u and u.cast
    if not c or (c.channel and true or false) ~= channel then
        return nil
    end
    local ni = f(c.notInterruptible and true or false)
    if channel then
        return f("Channel"), f("Channel"), f(136243), f(1000), f(4000), f(false), ni, f(100), f(false), f(0), 1
    end
    return f("Cast"), f("Cast"), f(136243), f(1000), f(2500), f(false), f(1), ni, f(100), 1, f(0)
end
install("UnitCastingInfo", function(unit)
    return castRead(unit, false)
end)
install("UnitChannelInfo", function(unit)
    return castRead(unit, true)
end)
-- A cast's duration object (UnitCastingDuration / UnitChannelDuration): plain, one per cast (W.secretDuration: a secret
-- one, which cannot be indexed); EvaluateRemainingDuration(curve) gives the curve at the seconds left (0 once over),
-- secret while reads are. Nothing when the unit casts no cast (or channel) of that sort.
local Duration = {}
Duration.__index = Duration
function Duration:EvaluateRemainingDuration(curve)
    local c = self.c
    return through(math.max(0, c.start + c.dur - clock), curve)
end
local function duration(unit, channel)
    local u = W.unit[unit]
    local c = u and u.cast
    if not c or (c.channel and true or false) ~= channel then
        return nil
    end
    c.start, c.dur = c.start or clock, c.dur or 2.5 -- a cast planted by a test without them starts now
    c.obj = c.obj or setmetatable({ c = c }, Duration)
    if W.secretDuration then
        return secret(c.obj)
    end
    return c.obj
end
install("UnitCastingDuration", function(unit)
    return duration(unit, false)
end)
install("UnitChannelDuration", function(unit)
    return duration(unit, true)
end)

-- The Cooldown Manager: BuffBarCooldownViewer (tracked bars), BuffIconCooldownViewer (tracked buff icons),
-- EssentialCooldownViewer and UtilityCooldownViewer (cooldowns: an item shows its linked aura's presence, no count or
-- bar is modelled), each with an item pool. W.cdm = { enabled (the cooldownViewerEnabled CVar), available, catalogue =
-- { [cooldownID] = { spellID =, overrideSpellID =, overrideTooltipSpellID =, linkedSpellIDs = {}, category = 0-8 } },
-- bar = { cooldownID, ... }, icon, essential, utility = { ... } (what the player placed, in order), secretId, secretIdx
-- (in combat a refresh writes an item's
-- cooldownID / a layout pass its layoutIndex secret), secretUnit (an item's auraDataUnit is secret while reads are;
-- unprobed), noUnit (a held item names no unit), shuffle (a layout pass hands the frames out in another order),
-- quietSwap (on PLAYER_TARGET_CHANGED an Essential or Utility item refreshes only while it holds a target aura, as the
-- client's do without a range check: one gone silent stays silent on the next target until a target UNIT_AURA),
-- lateSwap n (after PLAYER_TARGET_CHANGED every viewer sees no aura on the new target for n frames, then its auras
-- arrive with a target UNIT_AURA: the owner's run of 2026-11-21 saw a Tracked Buffs icon dark ~0.4-0.6 s after a swap
-- onto a mob with the aura), filtered ({ [spellID] = true }: a linked aura the viewers' filtered aura scan misses, a
-- harmful one on the player: the item's refresh writes the count "" holding none, then binds it, as the client's
-- RefreshActive does through RefreshLinkedSpell, which calls the item's MarkDirty when the linked spell changed: the
-- bar item's Clean is not modelled) }. Fake.cdmExpire(unit, spell): the aura runs out with no aura event.
-- What an item shows comes from its cached info, as the client's: the data provider's entry, copied from W.cdm.catalogue
-- at login and on the provider's events (PROVIDER), taken by the item when its cooldownID is set (a layout pass, a data
-- pass with another ID or forced) and patched on COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED. Editing W.cdm.catalogue alone
-- changes only what C_CooldownViewer answers; the viewers take a rebuilt one at their next layout or data pass (the
-- client's provider tells them: a test calls Fake.cdmLayout or Fake.cdmData). An aura event writes no cooldownID; a
-- layout, a data pass and a tracked bar's expiry (all items refreshed, IDs written, as before) do.
-- W.aura[unit][spellID] = { stacks =, expires = GetTime() at its end, duration = } on "player" and "target": the
-- player's own auras (Fake.setAura). The viewers lay out at login and on Fake.cdmLayout(), refresh their items on
-- UNIT_AURA and PLAYER_TARGET_CHANGED, push a tracked bar's SetMinMaxValues(0, duration) and SetValue(seconds left)
-- every frame while its aura is up (an expired aura is dropped), and do nothing while hidden (Fake.cdmEnable(false):
-- the CVar off, the viewers hidden, CVAR_UPDATE); Fake.cdmData() is a data change that keeps the item counts (only the
-- viewers' RefreshData runs). The count text gets SetText(a secret number) when reads are secret,
-- else the client's string ("" for one stack or none). Fake.touched lists every call made on a Cooldown Manager frame
-- from outside the fake Cooldown Manager (its own calls and the hook bodies' frames excluded); Fake.hooks counts
-- hooksecurefunc calls.
local inBlizz = false
Fake.touched, Fake.hooks = {}, 0
local BFrame = setmetatable({}, { __index = Frame })
BFrame.__index = BFrame
for _, m in ipairs({
    "Show",
    "Hide",
    "SetShown",
    "SetAlpha",
    "SetPoint",
    "ClearAllPoints",
    "SetSize",
    "SetWidth",
    "SetHeight",
    "SetParent",
    "SetScale",
    "SetValue",
    "SetMinMaxValues",
    "SetText",
    "EnableMouse",
    "SetMouseMotionEnabled",
    "SetScript",
    "SetFrameStrata",
    "RegisterEvent",
    "UnregisterEvent",
}) do
    local base = Frame[m] or noop
    BFrame[m] = function(self, ...)
        if not inBlizz then
            Fake.touched[#Fake.touched + 1] = m
        end
        return base(self, ...)
    end
end
local function bframe(parent, kind)
    return setmetatable({
        kind = kind or "Frame",
        scripts = {},
        events = {},
        deps = {},
        min = 0,
        max = 1,
        shown = true,
        parent = parent,
    }, BFrame)
end

install("hooksecurefunc", function(t, k, fn)
    if type(t) == "string" then
        t, k, fn = _G, t, k
    end
    local orig = t[k]
    if type(orig) ~= "function" then
        error("hooksecurefunc: " .. tostring(k) .. " is not a function")
    end
    Fake.hooks = Fake.hooks + 1
    rawset(t, k, function(...)
        local a, b = orig(...)
        local was = inBlizz
        inBlizz = false
        fn(...)
        inBlizz = was
        return a, b
    end)
end)
install("InCombatLockdown", function()
    return W.combat and true or false
end)
install("C_CVar", {
    GetCVarBool = function(name)
        if name == "cooldownViewerEnabled" then
            return W.cdm.enabled and true or false
        end
    end,
})
install("C_CooldownViewer", {
    IsCooldownViewerAvailable = function()
        return W.cdm.available and true or false
    end,
    GetCooldownViewerCategorySet = function(cat, allowUnlearned)
        local out = {}
        for id, info in pairs(W.cdm.catalogue) do
            if info.category == cat and (allowUnlearned or not (W.cdm.unlearned and W.cdm.unlearned[id])) then
                out[#out + 1] = id
            end
        end
        table.sort(out)
        return out
    end,
    GetCooldownViewerCooldownInfo = function(id)
        local info = W.cdm.catalogue[id]
        if not info then
            return nil
        end
        local c = { cooldownID = id, linkedSpellIDs = {} } -- never nil, as the client's
        for k, v in pairs(info) do
            c[k] = v
        end
        return c
    end,
})

install("UnitClass", function()
    return "Class", "CLASS", W.classID or 11
end)
install("GetSpecialization", function()
    return 1 -- Forever: one spec per class
end)

local UNITS = { "player", "target" }
local nextAuraId = 0
local targetLate = 0 -- frames until a swapped-to target's auras arrive (W.cdm.lateSwap)
-- The client's filtered scan.
local function findAura(info)
    if not info then
        return nil
    end
    local missed = W.cdm.filtered
    for u = 1, 2 do
        local auras = W.aura[UNITS[u]]
        if auras and not (u == 2 and targetLate > 0) then
            local a = auras[info.spellID] or auras[info.overrideSpellID or 0] or auras[info.overrideTooltipSpellID or 0]
            local links = info.linkedSpellIDs
            for j = 1, links and #links or 0 do
                if not (missed and missed[links[j]]) then
                    a = a or auras[links[j]]
                end
            end
            if a then
                return a, UNITS[u]
            end
        end
    end
end

local function bind(item, a, unit)
    item.aura = a
    if a then
        if not a.id then
            nextAuraId = nextAuraId + 1
            a.id = nextAuraId
        end
        item.auraInstanceID = hidden() and secret(a.id) or a.id
        item.auraDataUnit = (hidden() and W.cdm.secretUnit) and secret(unit) or not W.cdm.noUnit and unit or nil
    else
        item.auraInstanceID, item.auraDataUnit = nil, nil
    end
    item.on = a and unit or nil
end
-- A buff item's RefreshActive with no aura that still runs: RefreshLinkedSpell (the linked spells only, no filter,
-- player first) binds one and, when the linked spell changed, MarkDirty. It writes no count.
local linkedOf = {} -- cooldownID -> the client's cooldownInfo.linkedSpellID
local function refreshActive(item)
    local info = item.info
    if not info then
        return
    end
    local changed, links = false, info.linkedSpellIDs
    for u = 1, 2 do
        local spell, a
        local auras = W.aura[UNITS[u]]
        for j = 1, (auras and links and not (u == 2 and targetLate > 0)) and #links or 0 do
            if auras[links[j]] then
                spell, a = links[j], auras[links[j]]
                break
            end
        end
        changed = linkedOf[item.cd] ~= spell or changed
        linkedOf[item.cd] = spell
        if a then
            bind(item, a, UNITS[u])
            break
        end
    end
    if changed then
        item:MarkDirty()
    end
end
local function refreshItem(item)
    local a, unit
    if item.cd then
        a, unit = findAura(item.info)
    end
    bind(item, a, unit)
    item.wrote = (item.wrote or 0) + 1 -- the count writes, for the suite
    local n = a and a.stacks or 0
    local fs = item.Icon and item.Icon.Applications or item.Applications and item.Applications.Applications
    if fs and hidden() then
        fs:SetText(secret(n))
    elseif fs then
        fs:SetText(n > 1 and tostring(n) or "")
    end
    if item.Bar and not a then
        item.Bar:SetMinMaxValues(0, 0)
        item.Bar:SetValue(0)
    end
    if not a and fs and item.cd then -- RefreshActive, after the count was written
        refreshActive(item)
    end
end

local provided = {} -- cooldownID -> the data provider's info (the client's GetCooldownInfoForID)
local function provide()
    provided = {}
    for id, info in pairs(W.cdm.catalogue) do
        local c = {}
        for k, v in pairs(info) do
            c[k] = v
        end
        provided[id] = c
    end
end
local function refresh(v, force) -- RefreshData; force: the provider's data changed (forceSet)
    local ids = W.cdm[v.which]
    for item in pairs(v.itemFramePool.active) do
        local cd = ids[item.idx]
        if cd ~= item.cd or force then -- SetCooldownID: the item takes the provider's info
            item.info = cd and provided[cd]
        end
        item.cd = cd
        if cd == nil then
            item.cooldownID = nil
        else
            item.cooldownID = (W.combat and W.cdm.secretId) and secret(cd) or cd
        end
        refreshItem(item)
    end
end

local function newItem(v)
    local item = bframe(v)
    v.made = v.made + 1
    item.slot = v.made
    item.MarkDirty = function(self) -- the item mixin's, called by method
        self.needsFullRefresh = true
    end
    if v.which == "bar" then
        item.Icon = bframe(item)
        item.Icon.Applications = bframe(item.Icon, "FontString")
        item.Bar = bframe(item, "StatusBar")
    elseif v.which == "icon" then
        item.Applications = bframe(item)
        item.Applications.Applications = bframe(item.Applications, "FontString")
    end
    return item
end

local function layout(v) -- RefreshLayout: release every item, acquire max(#ids, 2) again, then RefreshData
    local pool = v.itemFramePool
    local rel = {}
    for item in pairs(pool.active) do
        rel[#rel + 1] = item
    end
    table.sort(rel, function(a, b) -- the last released is acquired first: unshuffled, each frame keeps its index
        return a.slot > b.slot
    end)
    for _, item in ipairs(rel) do
        pool.active[item] = nil
        item.cooldownID, item.layoutIndex, item.idx, item.cd, item.info = nil, nil, nil, nil, nil
        item.auraInstanceID, item.auraDataUnit, item.aura, item.on = nil, nil, nil, nil
        item:Hide()
        pool.inactive[#pool.inactive + 1] = item
    end
    if W.cdm.shuffle then
        local inactive, n = pool.inactive, #pool.inactive
        for i = 1, math.floor(n / 2) do
            inactive[i], inactive[n + 1 - i] = inactive[n + 1 - i], inactive[i]
        end
    end
    for i = 1, math.max(#W.cdm[v.which], 2) do
        local item = table.remove(pool.inactive) or newItem(v)
        pool.active[item] = true
        item.idx = i
        item.layoutIndex = (W.combat and W.cdm.secretIdx) and secret(i) or i
        v:OnAcquireItemFrame(item)
        item:Show()
    end
    v:RefreshData() -- method-dispatched, as the client does (a hook sees it)
end

local viewers = {}
local function blizz(fn, v)
    local was = inBlizz
    inBlizz = true
    fn(v)
    inBlizz = was
end
local function tickBars(v)
    if not v:IsVisible() then
        return
    end
    local now = clock
    for item in pairs(v.itemFramePool.active) do
        local a = item.aura
        if a and item.Bar then
            local left = a.expires - now
            if left <= 0 then
                for u = 1, 2 do
                    local auras = W.aura[UNITS[u]]
                    for spell, x in pairs(auras) do
                        if x == a then
                            auras[spell] = nil
                        end
                    end
                end
                for k = 1, #viewers do
                    refresh(viewers[k])
                end
            else
                item.Bar:SetMinMaxValues(0, a.duration)
                item.Bar:SetValue(hidden() and secret(left) or left)
            end
        end
    end
end
local function viewerEvent(v, event)
    if event == "PLAYER_LOGIN" then
        v.shown = W.cdm.enabled and true or false
        if v.shown then
            layout(v)
        end
    elseif not v:IsVisible() then
        return
    elseif
        event == "PLAYER_TARGET_CHANGED"
        and W.cdm.quietSwap
        and (v.which == "essential" or v.which == "utility")
    then
        for item in pairs(v.itemFramePool.active) do
            if item.on == "target" then
                refreshItem(item)
            end
        end
    elseif event == "COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED" then
        for item in pairs(v.itemFramePool.active) do -- SetOverrideSpell, then the item's own RefreshData
            local now = item.info and W.cdm.catalogue[item.cd]
            if now and now.overrideSpellID ~= item.info.overrideSpellID then
                item.info.overrideSpellID = now.overrideSpellID
                refreshItem(item)
            end
        end
    else
        for item in pairs(v.itemFramePool.active) do
            refreshItem(item) -- the item's refresh: only a layout or a data pass writes a cooldownID
        end
    end
end
-- The four viewers (built again by a reload), each with its item pool, in Fake.viewers in this order.
local VIEWER_NAMES = {
    bar = "BuffBarCooldownViewer",
    icon = "BuffIconCooldownViewer",
    essential = "EssentialCooldownViewer",
    utility = "UtilityCooldownViewer",
}
local function makeViewers()
    for k = #viewers, 1, -1 do
        viewers[k] = nil
    end
    for _, which in ipairs({ "bar", "icon", "essential", "utility" }) do
        local v = bframe(_G.UIParent)
        v.which, v.made = which, 0
        v.itemFramePool = {
            active = {},
            inactive = {},
            EnumerateActive = function(pool)
                return pairs(pool.active)
            end,
        }
        v.OnAcquireItemFrame = function() end
        v.RefreshData = function(self, _, force) -- the viewer's own: a layout pass or a data change (forced)
            refresh(self, force)
        end
        v.events = {
            PLAYER_LOGIN = true,
            UNIT_AURA = true,
            PLAYER_TARGET_CHANGED = true,
            COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED = true,
        }
        v.scripts.OnEvent = function(self, event)
            local was = inBlizz
            inBlizz = true
            viewerEvent(self, event)
            inBlizz = was
        end
        v.scripts.OnUpdate = function(self)
            blizz(tickBars, self)
        end
        install(VIEWER_NAMES[which], v)
        Fake.frames[#Fake.frames + 1] = v
        viewers[#viewers + 1] = v
    end
end
makeViewers()
Fake.viewers = viewers

-- A layout pass on every viewer (the player changed the layout, a full aura update, a show).
function Fake.cdmLayout()
    for k = 1, #viewers do
        if viewers[k]:IsVisible() then
            blizz(layout, viewers[k])
        end
    end
end

local function forced(v)
    v:RefreshData(nil, true) -- method-dispatched: a hook sees it
end
-- A data change that keeps each viewer's item count (a drag reorder, a swap, a change at the 2-item minimum): the
-- client calls only RefreshData, no frame is acquired and no event is sent.
function Fake.cdmData()
    for k = 1, #viewers do
        if viewers[k]:IsVisible() then
            blizz(forced, viewers[k])
        end
    end
end

-- Sets (stacks a number) or removes (stacks nil) an aura on unit and sends UNIT_AURA.
function Fake.setAura(unit, spell, stacks, seconds)
    local auras = W.aura[unit]
    if stacks == nil then
        auras[spell] = nil
    else
        local a = auras[spell] or {}
        a.stacks, a.duration = stacks, seconds or 30
        a.expires = clock + (seconds or 30)
        auras[spell] = a
    end
    Fake.event("UNIT_AURA", unit)
end

-- The aura runs out and no aura event has come: a Tracked Buffs icon holding it gets its OnCooldownDone, which runs
-- RefreshActive alone (an icon has no OnUpdate that refreshes it).
function Fake.cdmExpire(unit, spell)
    local a = W.aura[unit][spell]
    W.aura[unit][spell] = nil
    for item in pairs(viewers[2].itemFramePool.active) do
        if a and item.aura == a then
            blizz(refreshActive, item)
        end
    end
end

-- The cooldownViewerEnabled CVar: the viewers show or hide (shown again: a layout pass), then CVAR_UPDATE.
function Fake.cdmEnable(on)
    W.cdm.enabled = on
    for k = 1, #viewers do
        local v = viewers[k]
        local was = v.shown
        v.shown = on and true or false
        if on and not was then
            blizz(layout, v)
        end
    end
    Fake.event("CVAR_UPDATE", "cooldownViewerEnabled", on and "1" or "0")
end

-- Driver
local sW, sH = secret(20), secret(2)
function Fake.tick(n)
    for _ = 1, n or 1 do
        if not loggedIn then
            Fake.event("PLAYER_LOGIN")
        end
        clock = clock + 1 / 60
        tickNo = tickNo + 1
        if targetLate > 0 then
            targetLate = targetLate - 1
            if targetLate == 0 then -- the new target's auras arrive: the viewers refresh on its UNIT_AURA
                Fake.event("UNIT_AURA", "target")
            end
        end
        local frames = Fake.frames
        for i = 1, #frames do
            local f = frames[i]
            local fn = f.scripts.OnUpdate
            if fn then
                fn(f, 1 / 60)
            end
        end
        local n0, keep = qN, 0
        for i = 1, n0 do
            local c = qClip[i]
            if qDue[i] <= tickNo then
                fireCount = fireCount + 1
                local fn = c.scripts.OnSizeChanged
                if fn and not (K.drop > 0 and fireCount % K.drop == 0) then
                    fn(c, sW, sH)
                end
            else
                keep = keep + 1
                qClip[keep], qDue[keep] = c, qDue[i]
            end
        end
        for i = n0 + 1, qN do -- queued by a script during this pass: next frame
            keep = keep + 1
            qClip[keep], qDue[keep] = qClip[i], qDue[i]
        end
        for i = keep + 1, qN do
            qClip[i] = nil
        end
        qN = keep
    end
end

function Fake.advance(seconds)
    Fake.tick(math.floor(seconds * 60 + 0.5))
end

-- The data provider's events (CooldownViewerSettingsDataProvider: its own rebuild; DATA_LOADED its first build,
-- CooldownViewerSettings.lua:856: a later one is assumed to rebuild it too).
local PROVIDER = {
    PLAYER_LOGIN = true,
    COOLDOWN_VIEWER_DATA_LOADED = true,
    COOLDOWN_VIEWER_TABLE_HOTFIXED = true,
    SPELLS_CHANGED = true,
    PLAYER_EQUIPMENT_CHANGED = true,
    PLAYER_PVP_TALENT_UPDATE = true,
    TRAIT_CONFIG_UPDATED = true,
    ACTIVE_PLAYER_SPECIALIZATION_CHANGED = true,
    ACTIVE_COMBAT_CONFIG_CHANGED = true,
    ACTIVE_TALENT_GROUP_CHANGED = true,
}
Fake.PROVIDER = PROVIDER

function Fake.event(name, ...)
    if PROVIDER[name] then
        provide()
    end
    if name == "PLAYER_LOGIN" then
        loggedIn = true
    elseif name == "PLAYER_TARGET_CHANGED" and W.cdm.lateSwap then
        targetLate = W.cdm.lateSwap
    end
    local frames = Fake.frames
    for i = 1, #frames do
        local f = frames[i]
        local reg = f.events[name]
        if reg and (reg == true or reg[(...)]) and f.scripts.OnEvent then
            f.scripts.OnEvent(f, name, ...)
        end
    end
end

-- A nameplate token comes (u: the unit table it names, shared with any other token of that unit) or goes (u nil).
function Fake.plate(tok, u)
    if u then
        W.unit[tok] = u
        Fake.event("NAME_PLATE_UNIT_ADDED", tok)
    else
        Fake.event("NAME_PLATE_UNIT_REMOVED", tok)
        W.unit[tok] = nil
    end
end

-- A cast starts on the token's unit (notInt: the cast's notInterruptible; channel: a channel; seconds: its length, 2.5
-- by default), with its START event; Fake.cast(tok, nil) ends the cast in progress with its STOP event (or how:
-- "INTERRUPTED", "FAILED"). The fake never ends a cast by itself: its seconds left stay 0 until it is ended.
function Fake.cast(tok, notInt, channel, how)
    local u = W.unit[tok]
    if notInt == nil then
        local c = u.cast
        u.cast = nil
        if c then
            Fake.event(c.channel and "UNIT_SPELLCAST_CHANNEL_STOP" or "UNIT_SPELLCAST_" .. (how or "STOP"), tok)
        end
        return
    end
    u.cast = { notInterruptible = notInt, channel = channel, start = clock, dur = how or 2.5 }
    Fake.event(channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", tok)
end

-- A pushback: the cast in progress on the token ends seconds later, with its DELAYED (a channel: CHANNEL_UPDATE) event.
function Fake.delay(tok, seconds)
    local c = W.unit[tok].cast
    c.dur = c.dur + seconds
    Fake.event(c.channel and "UNIT_SPELLCAST_CHANNEL_UPDATE" or "UNIT_SPELLCAST_DELAYED", tok)
end

-- PLAYER_LOGIN, then frames until the library's self-test has a verdict (at most 120). Returns that verdict.
function Fake.login()
    if not loggedIn then
        Fake.event("PLAYER_LOGIN")
    end
    local lib = rawget(_G, "LibStub") and _G.LibStub("LibHiddenValues-1.0", true)
    for _ = 1, 120 do
        if not lib or lib.stVerdict ~= nil and not lib.st then
            break
        end
        Fake.tick(1)
    end
    return lib and lib.stVerdict
end

-- A secret of v (the fake's own kind), for a test to plant in a field the library reads.
Fake.secret = secret

function Fake.set(knob, value)
    if knob == "refuse" then
        install(value, function()
            error(value .. " refused")
        end)
    elseif K[knob] ~= nil or knob == "closed" then
        if knob == "seed" then -- Park-Miller stays at 0 (no jitter) and needs a whole seed below 2^31 - 1
            assert(
                type(value) == "number" and value >= 1 and value <= 2147483646 and value % 1 == 0,
                "seed 1 to 2^31 - 2"
            )
        end
        K[knob] = value
    else
        error("unknown knob " .. tostring(knob))
    end
end

function Fake.restore()
    for name in pairs(installed) do
        rawset(_G, name, saved[name])
    end
    installed, saved = {}, {}
end

-- The library, file by file in TOC order. minor: load it under another minor number (upgrade tests).
function Fake.loadLibrary(minor)
    for line in io.lines(root .. "LibHiddenValues.toc") do
        line = line:gsub("\r", ""):gsub("%s+$", "")
        if line ~= "" and not line:match("^#") then
            local path = root .. line:gsub("\\", "/")
            local f = assert(io.open(path, "rb"))
            local src = f:read("*a")
            f:close()
            if minor then
                src = src:gsub('"LibHiddenValues%-1%.0", %d+', '"LibHiddenValues-1.0", ' .. minor)
            end
            assert(loadstring(src, "@" .. path))()
        end
    end
    -- Globals the library or LibStub created are restored with the rest.
    if not installed.LibStub then
        installed.LibStub, saved.LibStub = true, nil
    end
end

if opts.before then
    opts.before(Fake)
end
if not opts.noLoad then
    Fake.loadLibrary()
end
return Fake
