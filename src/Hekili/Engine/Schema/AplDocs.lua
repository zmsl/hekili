-- Engine/Schema/AplDocs.lua: the APL contract's words (L2409, code design 2.3, 3.1, 3.5, 3.6; research 7.1, 17, 18; lane
-- C3): what a player reads about an option, entry type, operator, name, field or issue, and the sentences a condition
-- reads back as. It names only the contract (Apl.lua, AplCondition.lua) and ns.L. The editors get it as part of the
-- contract; nothing the engine runs reads it.
--
-- Row, what a condition reads back as (Describe): { id (its node), depth, group, implied, text (one whole sentence; the
-- names in it are the caller's labels, `{spell:id}` tokens), spans (the names' zones in it: { from, to, kind = "name" | "code",
-- key = <topic, or nil> }), expr (the node's own text), fallback (true: no words fit, so the text stands in the sentence
-- as written: a name nobody describes, or a check the row cannot split) }
-- Words of a name: { label, info (one line), type, say, zero, item, example, see, first }. Names with one and the same row of words mean
-- the same: a list offers one of them, `first` (nil: the first by the alphabet). say: { yes, no }, or one sentence per
-- comparator; its slots are the names the keyword holds, then the value; a comparator it lacks, or a value that is no
-- plain number, is said with the label instead. zero: { yes, no }, what "is 0" and "is more than 0" mean. item: the words
-- when the object is an item. A state name's words from a Register* call (Fields.lua "state") have the same label, type,
-- say and fields; their one line is `doc`.

local _, ns = ...

local L = ns.L
local Apl = ns.Apl
local Condition = Apl.Condition
local insert, concat = table.insert, table.concat

local Docs = {}
Apl.Docs = Docs

-- Sentences

-- six comparators, in this order
local ORDER = { ">", ">=", "<", "<=", "=", "!=" }
local function compare(list)
    local out = {}
    for i, op in ipairs(ORDER) do
        out[op] = list[i]
    end
    return out
end
local function flipped(say)
    return { yes = say.no, no = say.yes }
end
local FLIP = { [">"] = "<=", [">="] = "<", ["<"] = ">=", ["<="] = ">", ["="] = "!=", ["!="] = "=" }

-- a named value with no sentences of its own: a setting, a variable, a state name
local PLAIN = compare({
    L["%s is more than %s"],
    L["%s is at least %s"],
    L["%s is less than %s"],
    L["%s is at most %s"],
    L["%s is %s"],
    L["%s is not %s"],
})
PLAIN.yes, PLAIN.no = L["%s is true"], L["%s is false"]
-- a field of an object: the object, the field's label, the value
local FIELD = compare({
    L["%s: %s is more than %s"],
    L["%s: %s is at least %s"],
    L["%s: %s is less than %s"],
    L["%s: %s is at most %s"],
    L["%s: %s is %s"],
    L["%s: %s is not %s"],
})
local ON = { yes = L["%s is on"], no = L["%s is off"] }
for op, s in pairs(PLAIN) do
    ON[op] = ON[op] or s
end
local HAVE = compare({
    L["You have more than %2$s %1$s"],
    L["You have at least %2$s %1$s"],
    L["You have less than %2$s %1$s"],
    L["You have at most %2$s %1$s"],
    L["You have exactly %2$s %1$s"],
    L["You do not have exactly %2$s %1$s"],
})
local STACKS = compare({
    L["%s has more than %s |4stack:stacks;"],
    L["%s has at least %s |4stack:stacks;"],
    L["%s has less than %s |4stack:stacks;"],
    L["%s has at most %s |4stack:stacks;"],
    L["%s has exactly %s |4stack:stacks;"],
    L["%s does not have exactly %s |4stack:stacks;"],
})
local TARGET_STACKS = compare({
    L["%s has more than %s |4stack:stacks; on your target"],
    L["%s has at least %s |4stack:stacks; on your target"],
    L["%s has less than %s |4stack:stacks; on your target"],
    L["%s has at most %s |4stack:stacks; on your target"],
    L["%s has exactly %s |4stack:stacks; on your target"],
    L["%s does not have exactly %s |4stack:stacks; on your target"],
})
local LEFT = compare({
    L["%s has more than %s left"],
    L["%s has at least %s left"],
    L["%s has less than %s left"],
    L["%s has at most %s left"],
    L["%s has exactly %s left"],
    L["%s does not have exactly %s left"],
})
local TARGET_LEFT = compare({
    L["%s has more than %s left on your target"],
    L["%s has at least %s left on your target"],
    L["%s has less than %s left on your target"],
    L["%s has at most %s left on your target"],
    L["%s has exactly %s left on your target"],
    L["%s does not have exactly %s left on your target"],
})
local READY_IN = compare({
    L["%s is ready in more than %s"],
    L["%s is ready in %s or more"],
    L["%s is ready in less than %s"],
    L["%s is ready in %s or less"],
    L["%s is ready in exactly %s"],
    L["%s is not ready in exactly %s"],
})
local COOLDOWN_LENGTH = compare({
    L["The cooldown of %s is longer than %s"],
    L["The cooldown of %s is %s or longer"],
    L["The cooldown of %s is shorter than %s"],
    L["The cooldown of %s is %s or shorter"],
    L["The cooldown of %s is exactly %s"],
    L["The cooldown of %s is not exactly %s"],
})
local CAST_TIME = compare({
    L["%s takes more than %s to cast"],
    L["%s takes at least %s to cast"],
    L["%s takes less than %s to cast"],
    L["%s takes at most %s to cast"],
    L["%s takes exactly %s to cast"],
    L["%s does not take exactly %s to cast"],
})
local SINCE = compare({
    L["You last used %s more than %s ago"],
    L["You last used %s at least %s ago"],
    L["You last used %s less than %s ago"],
    L["You last used %s at most %s ago"],
    L["You last used %s exactly %s ago"],
    L["You did not last use %s exactly %s ago"],
})
local RANK = compare({
    L["The talent %s has more than %s |4rank:ranks;"],
    L["The talent %s has at least %s |4rank:ranks;"],
    L["The talent %s has less than %s |4rank:ranks;"],
    L["The talent %s has at most %s |4rank:ranks;"],
    L["The talent %s has exactly %s |4rank:ranks;"],
    L["The talent %s does not have exactly %s |4rank:ranks;"],
})
local SPREAD = compare({
    L["%s is on more than %s |4enemy:enemies;"],
    L["%s is on at least %s |4enemy:enemies;"],
    L["%s is on less than %s |4enemy:enemies;"],
    L["%s is on at most %s |4enemy:enemies;"],
    L["%s is on exactly %s |4enemy:enemies;"],
    L["%s is not on exactly %s |4enemy:enemies;"],
})
local ENEMIES = compare({
    L["You face more than %s |4enemy:enemies;"],
    L["You face at least %s |4enemy:enemies;"],
    L["You face less than %s |4enemy:enemies;"],
    L["You face at most %s |4enemy:enemies;"],
    L["You face exactly %s |4enemy:enemies;"],
    L["You do not face exactly %s |4enemy:enemies;"],
})
local FIGHT_ENDS = compare({
    L["The fight ends in more than %s"],
    L["The fight ends in %s or more"],
    L["The fight ends in less than %s"],
    L["The fight ends in %s or less"],
    L["The fight ends in exactly %s"],
    L["The fight does not end in exactly %s"],
})
local FIGHT_RAN = compare({
    L["You have been in combat for more than %s"],
    L["You have been in combat for %s or more"],
    L["You have been in combat for less than %s"],
    L["You have been in combat for %s or less"],
    L["You have been in combat for exactly %s"],
    L["You have not been in combat for exactly %s"],
})
local GCD_ENDS = compare({
    L["The global cooldown ends in more than %s"],
    L["The global cooldown ends in %s or more"],
    L["The global cooldown ends in less than %s"],
    L["The global cooldown ends in %s or less"],
    L["The global cooldown ends in exactly %s"],
    L["The global cooldown does not end in exactly %s"],
})
local TARGET_DIES = compare({
    L["Your target dies in more than %s"],
    L["Your target dies in %s or more"],
    L["Your target dies in less than %s"],
    L["Your target dies in %s or less"],
    L["Your target dies in exactly %s"],
    L["Your target does not die in exactly %s"],
})
local UP = { yes = L["%s is up"], no = L["%s is not up"] }
local TARGET_UP = { yes = L["%s is on your target"], no = L["%s is not on your target"] }
local OFF_COOLDOWN = { yes = L["%s is off cooldown"], no = L["%s is on cooldown"] }
local KNOWN = { yes = L["You know %s"], no = L["You do not know %s"] }
local OWNED = { yes = L["You have %s"], no = L["You do not have %s"] }
local CLOSED = { yes = L["The window %s is closed"], no = L["The window %s is open"] }
local PET_OUT = { yes = L["Your pet is out"], no = L["Your pet is not out"] }
local SUMMON_OUT = { yes = L["%s is out"], no = L["%s is not out"] }

-- The names' words. One table per namespace, its fields by the keys NAMES has them under (apl_docs_spec.lua holds the two
-- together); `info` answers "what is it now?" for a value and "when is it yes?" for a yes/no.

local function with(fields, more)
    local out = {}
    for _, t in ipairs({ fields, more }) do
        for k, v in pairs(t) do
            out[k] = v
        end
    end
    return out
end
local STACK = { label = L["Stacks"], info = L["Its stacks now; 0 while it is not up."], say = STACKS, first = "stack" }
local MAX_STACK = { label = L["Max Stacks"], info = L["The most stacks it can have."] }
local TICKS = { label = L["Ticks Done"], info = L["How many times it has ticked."] }
local TICKS_LEFT = { label = L["Ticks Left"], info = L["How many ticks are still to come."] }
local TICK_TIME = { label = L["Tick Time"], info = L["The time between two ticks."] }
local AURA = {
    up = { label = L["Is Up"], info = L["Yes while it is up."], say = UP },
    down = { label = L["Is Not Up"], info = L["Yes while it is not up."], say = flipped(UP) },
    ticking = { label = L["Ticking"], info = L["Yes while it is up, the same as Is Up."], say = UP },
    refreshable = {
        label = L["Refreshable"],
        info = L["Yes when it is not up, or has less than 30 percent of its duration left."],
        say = { yes = L["%s can be refreshed"], no = L["%s cannot be refreshed yet"] },
    },
    at_max_stacks = {
        label = L["At Max Stacks"],
        info = L["Yes while it has the most stacks it can have."],
        say = { yes = L["%s has all its stacks"], no = L["%s does not have all its stacks"] },
    },
    react = STACK,
    count = STACK,
    stack = STACK,
    stacks = STACK,
    max_stack = MAX_STACK,
    max_stacks = MAX_STACK,
    stack_pct = { label = L["Stack Percent"], info = L["Its stacks as a share of the most it can have."] },
    value = { label = L["Value"], info = L["The number the effect carries; 0 while it is not up."] },
    stack_value = { label = L["Value of All Stacks"], info = L["Its value times its stacks."] },
    remains = {
        label = L["Time Left"],
        info = L["The time until it ends; 0 while it is not up."],
        say = LEFT,
        zero = flipped(UP),
    },
    duration = { label = L["Duration"], info = L["How long it lasts in full."] },
    time_to_refresh = {
        label = L["Time to Refreshable"],
        info = L["The time until less than 30 percent of its duration is left."],
    },
    tick_time = TICK_TIME,
    tick_time_remains = {
        label = L["Time to Next Tick"],
        info = L["The time until it ticks again; 3600 while it is not up."],
    },
    ticks = TICKS,
    ticks_remain = TICKS_LEFT,
}
local TARGET_STACK = { label = STACK.label, info = STACK.info, say = TARGET_STACKS, first = "stack" }
local ON_TARGET = { label = AURA.up.label, info = L["Yes while it is on your target."], say = TARGET_UP }
local DEBUFF = with(AURA, {
    up = ON_TARGET,
    ticking = { label = AURA.ticking.label, info = AURA.ticking.info, say = TARGET_UP },
    down = { label = AURA.down.label, info = L["Yes while it is not on your target."], say = flipped(TARGET_UP) },
    remains = {
        label = AURA.remains.label,
        info = AURA.remains.info,
        say = TARGET_LEFT,
        zero = flipped(TARGET_UP),
    },
    tick_time_remains = {
        label = AURA.tick_time_remains.label,
        info = L["The time until it ticks again; 0 while it is not up."],
    },
    react = TARGET_STACK,
    count = TARGET_STACK,
    stack = TARGET_STACK,
    stacks = TARGET_STACK,
    apply_duration = { label = L["Full Duration"], info = L["How long a fresh one lasts."] },
    pmultiplier = {
        label = L["Damage Multiplier"],
        info = L["How much your bonuses raised its damage when you applied it; 0 while it is not up."],
    },
})
local CHARGES = { label = L["Charges"], info = L["The charges you have now."] }
local MAX_CHARGES = { label = L["Max Charges"], info = L["The most charges it can hold."], first = "max_charges" }
local RECHARGE =
    { label = L["Recharge Time"], info = L["How long one charge takes to come back."], first = "recharge_time" }
local FULL_CHARGES = { label = L["Time to Max Charges"], info = L["The time until every charge is back."] }
local COOLDOWN = {
    recharge_time = RECHARGE,
    full_recharge_time = FULL_CHARGES,
    time_to_max_charges = FULL_CHARGES,
    charges = CHARGES,
    max_charges = MAX_CHARGES,
    charges_fractional = {
        label = L["Charges with Progress"],
        info = L["The charges you have, plus how much of the next one is back, such as 1.5."],
    },
}
local READY = {
    label = L["Ready"],
    info = L["Yes when it is off cooldown, or when you do not know it; no while it is switched off."],
    say = OFF_COOLDOWN,
}
local EXPECTED_LEFT = {
    label = L["Expected Time Left"],
    info = L["The time until it is ready, at the speed its cooldown has run so far."],
}
local EXPECTED_LENGTH =
    { label = L["Expected Length"], info = L["How long its cooldown lasts, at the speed it has run so far."] }
local LENGTH = { label = L["Cooldown Length"], info = L["How long its cooldown lasts in full."], say = COOLDOWN_LENGTH }
local IS_KNOWN = {
    label = L["Known"],
    info = L["Yes when you have learned it."],
    say = KNOWN,
    item = { label = L["Owned"], info = L["Yes when you have it and can use it."], say = OWNED },
}
local CAST = {
    label = L["Cast Time"],
    info = L["How long it takes to cast; 0 when it is instant."],
    say = CAST_TIME,
    zero = { yes = L["%s is instant"], no = L["%s is not instant"] },
}
local DIES = {
    label = L["Time to Die"],
    info = L["The time until your target dies, as estimated; 3600 while nothing is known."],
    say = TARGET_DIES,
    first = "time_to_die",
}
local OF_TARGET = L["Yes when this is true of your target."]
local HEALTH_NOW = { label = L["Health"], info = L["Its health from 0 to 100, as estimated."] }
local HEALTH_MAX = { label = L["Max Health"], info = L["Always 100: the game hides the real number."] }
local HEALTH_PCT = { label = L["Health Percent"], info = L["Its health as a percentage of its full health."] }
local WAS_LAST = { yes = L["%s was your last cast"], no = L["%s was not your last cast"] }
local PET_IS = { label = L["Out"], info = L["Yes while your pet is out."], say = PET_OUT, first = "up" }
local GCD_LENGTH = { label = L["Length"], info = L["How long your global cooldown lasts now."], first = "max" }
local ONE_PET = { label = L["One Pet Is Out"], info = L["Yes while the pet of that name is out."], say = SUMMON_OUT }

Docs.NS = {
    buff = {
        label = L["Buff"],
        info = L["An effect on you."],
        example = "buff.casting.up", -- l10n: verbatim
        fields = with(AURA, {
            mine = {
                label = L["Cast by You"],
                info = L["Yes when you cast it."],
                say = { yes = L["%s was cast by you"], no = L["%s was not cast by you"] },
            },
            icd_ready = {
                label = L["Can Trigger"],
                info = L["Yes when enough time has passed for it to trigger again."],
                say = { yes = L["%s can trigger again"], no = L["%s cannot trigger again yet"] },
            },
            icd_remains = { label = L["Time to Next Trigger"], info = L["The time until it can trigger again."] },
            cooldown_remains = {
                label = L["Cooldown Left"],
                info = L["The time until the ability of the same name is ready."],
            },
            last_trigger = {
                label = L["Last Gained"],
                info = L["When you last gained it, counted from the start of combat."],
            },
            last_expire = { label = L["Last Ended"], info = L["When it last ended, counted from the start of combat."] },
        }),
    },
    debuff = { label = L["Debuff"], info = L["An effect on your target."], fields = DEBUFF },
    dot = {
        label = L["Damage over Time"],
        info = L["An effect on your target, the same as Debuff."],
        fields = DEBUFF,
    },
    active_dot = {
        label = L["Enemies with Debuff"],
        info = L["How many enemies have your effect on them."],
        say = SPREAD,
    },
    cooldown = {
        label = L["Cooldown"],
        info = L["When an ability is ready again."],
        fields = with(COOLDOWN, {
            ready = READY,
            up = READY,
            remains = {
                label = L["Time Left"],
                info = L["The time until it is ready; 0 when it is."],
                say = READY_IN,
                zero = OFF_COOLDOWN,
            },
            remains_expected = EXPECTED_LEFT,
            remains_guess = EXPECTED_LEFT,
            duration = LENGTH,
            duration_expected = EXPECTED_LENGTH,
            duration_guess = EXPECTED_LENGTH,
            recharge = RECHARGE,
            charges_max = MAX_CHARGES,
        }),
    },
    action = {
        label = L["Ability"],
        info = L["One of your abilities: what it costs, how long it takes, and whether you can use it."],
        fields = with(COOLDOWN, {
            enabled = IS_KNOWN,
            known = IS_KNOWN,
            disabled = {
                label = L["Switched Off"],
                info = L["Yes when it is switched off in the options or by a toggle."],
                say = { yes = L["%s is switched off"], no = L["%s is not switched off"] },
            },
            ready = {
                label = L["Ready to Use"],
                info = L["Yes when you can use it now; one that costs energy or focus counts when it will be ready within the forecast."],
                say = { yes = L["%s is usable soon enough"], no = L["%s is not usable soon enough"] },
            },
            in_range = {
                label = L["In Range"],
                info = L["Yes when your target is in its range, or it has none."],
                say = { yes = L["Your target is in range of %s"], no = L["Your target is out of range of %s"] },
            },
            in_flight = {
                label = L["In Flight"],
                info = L["Yes while it is on its way to your target."],
                say = { yes = L["%s is on its way to your target"], no = L["%s is not on its way to your target"] },
            },
            executing = {
                label = L["Being Used"],
                info = L["Yes while you cast it, and until the global cooldown it started ends."],
                say = { yes = L["You are using %s"], no = L["You are not using %s"] },
            },
            channeling = {
                label = L["Being Channeled"],
                info = L["Yes while you channel it."],
                say = { yes = L["You are channeling %s"], no = L["You are not channeling %s"] },
            },
            cooldown_react = READY,
            ticking = ON_TARGET,
            cost = { label = L["Cost"], info = L["What it costs you now."] },
            cast_regen = {
                label = L["Cost as a Negative"],
                info = L["Its cost as a number below 0."],
            },
            damage = { label = L["Damage"], info = L["The damage the class module gives it; 1 when it gives none."] },
            crit_pct_current = {
                label = L["Critical Strike Chance"],
                info = L["The chance that it strikes critically."],
            },
            cast = CAST,
            cast_time = CAST,
            execute_time = {
                label = L["Time to Use"],
                info = L["Its cast time or its global cooldown, whichever is longer."],
            },
            execute_remains = {
                label = L["Time Until Used"],
                info = L["The time until its cast and its global cooldown are over; 0 while you do not use it."],
            },
            channel_remains = {
                label = L["Channel Time Left"],
                info = L["The time until your channel of it ends; 0 while you do not channel it."],
            },
            travel_time = { label = L["Travel Time"], info = L["How long it flies to your target."] },
            in_flight_remains = {
                label = L["Time to Hit"],
                info = L["The time until it reaches your target; 0 while it is not in flight."],
            },
            remains = {
                label = L["Effect Time Left"],
                info = L["The time its effect has left on your target."],
                say = TARGET_LEFT,
                zero = flipped(TARGET_UP),
            },
            gcd = { label = L["Global Cooldown"], info = L["The global cooldown it starts."] },
            cooldown = LENGTH,
            ready_time = {
                label = L["Time to Ready"],
                info = L["The time until you can use it, waiting for its cost too; 999 when you cannot."],
            },
            usable_in = {
                label = L["Cooldown Left"],
                info = L["The time until its cooldown ends."],
                say = READY_IN,
                zero = OFF_COOLDOWN,
            },
            time_since = { label = L["Time Since Use"], info = L["The time since you last used it."], say = SINCE },
            last_used = { label = L["Last Used"], info = L["When you last used it, counted from the start of combat."] },
            ticks = TICKS,
            ticks_remain = TICKS_LEFT,
            tick_time = TICK_TIME,
        }),
    },
    talent = {
        label = L["Talent"],
        info = L["One of your talents."],
        fields = {
            enabled = {
                label = L["Taken"],
                info = L["Yes when you have at least one point in it."],
                say = { yes = L["You have the talent %s"], no = L["You do not have the talent %s"] },
            },
            rank = { label = L["Rank"], info = L["Your points in it; 0 when you have none."], say = RANK },
        },
    },
    settings = {
        label = L["Setting"],
        info = L["An option of your specialization, as you set it."],
        say = ON,
        self = true,
    },
    variable = {
        label = L["Variable"],
        info = L["A value this priority works out itself, in its Set Variable entries."],
        say = PLAIN,
        self = true,
    },
    toggle = { label = L["Toggle"], info = L["One of the Hekili switches, such as Cooldowns."], say = ON },
    window = {
        label = L["Rotation Window"],
        info = L["A stretch of time the priority opens and closes itself, with steps in order."],
        fields = {
            up = {
                label = L["Open"],
                info = L["Yes while it is open."],
                say = { yes = L["The window %s is open"], no = L["The window %s is closed"] },
            },
            down = {
                label = L["Closed"],
                info = L["Yes while it is closed."],
                say = CLOSED,
            },
            done = {
                label = L["Finished"],
                info = L["Yes when it is open and all its steps are done."],
                say = { yes = L["The window %s is finished"], no = L["The window %s is not finished"] },
            },
            remains = {
                label = L["Time Left"],
                info = L["The time until it closes; 0 while it is closed."],
                say = LEFT,
                zero = CLOSED,
            },
            elapsed = { label = L["Time Open"], info = L["How long it has been open."] },
            step = { label = L["Step"], info = L["The number of the step that comes next; 0 while it is closed."] },
        },
        more = {
            ["^next%.[%w_]+$"] = {
                label = L["Next Step"],
                info = L["Yes when this ability is the step that comes next."],
                say = {
                    yes = L["%2$s is next in the window %1$s"],
                    no = L["%2$s is not next in the window %1$s"],
                },
                object = "ability",
            },
        },
    },
    prev = {
        label = L["Last Ability"],
        info = L["Yes when this was the last ability you used. With a number, so many uses back: 1 is the last."],
        say = WAS_LAST,
    },
    prev_gcd = {
        label = L["Last on Global Cooldown"],
        info = L["The same as Last Ability, counting only abilities on the global cooldown."],
        say = {
            yes = L["%s was your last cast on the global cooldown"],
            no = L["%s was not your last cast on the global cooldown"],
        },
    },
    prev_off_gcd = {
        label = L["Last off Global Cooldown"],
        info = L["The same as Last Ability, counting only abilities off the global cooldown."],
        say = {
            yes = L["%s was your last cast off the global cooldown"],
            no = L["%s was not your last cast off the global cooldown"],
        },
    },
    target = {
        label = L["Target"],
        info = L["The enemy you have targeted."],
        example = "target.time_to_die>10", -- l10n: verbatim
        fields = {
            exists = {
                label = L["Exists"],
                info = L["Yes when you have a target."],
                say = { yes = L["You have a target"], no = L["You have no target"] },
            },
            in_range = {
                label = L["Close By"],
                info = L["Yes when your target is within about 8 yd, or when its distance is not known."],
                say = { yes = L["Your target is close by"], no = L["Your target is not close by"] },
            },
            casting = {
                label = L["Casting"],
                info = L["Yes while your target casts a spell you can interrupt."],
                say = {
                    yes = L["Your target is casting a spell you can interrupt"],
                    no = L["Your target is not casting a spell you can interrupt"],
                },
            },
            moving = {
                label = L["Moving"],
                info = L["Yes while your target moves; no in combat, where the game hides it."],
                say = { yes = L["Your target is moving"], no = L["Your target is not moving"] },
            },
            ttd_known = {
                label = L["Time to Die Known"],
                info = L["Yes when there is an estimate of when your target dies."],
                say = {
                    yes = L["It is known when your target dies"],
                    no = L["It is not known when your target dies"],
                },
            },
            is_targeting_player = {
                label = L["Targets You"],
                info = L["Yes while your target has you as its target."],
                say = { yes = L["Your target is targeting you"], no = L["Your target is not targeting you"] },
            },
            is_boss = {
                label = L["Is a Boss"],
                info = OF_TARGET,
                say = { yes = L["Your target is a boss"], no = L["Your target is not a boss"] },
            },
            is_add = {
                label = L["Is Not a Boss"],
                info = L["Yes when your target is not a boss."],
                say = { yes = L["Your target is not a boss"], no = L["Your target is a boss"] },
            },
            is_dead = {
                label = L["Is Dead"],
                info = OF_TARGET,
                say = { yes = L["Your target is dead"], no = L["Your target is not dead"] },
            },
            is_dummy = {
                label = L["Is a Training Dummy"],
                info = OF_TARGET,
                say = { yes = L["Your target is a training dummy"], no = L["Your target is not a training dummy"] },
            },
            is_player = {
                label = L["Is a Player"],
                info = OF_TARGET,
                say = { yes = L["Your target is a player"], no = L["Your target is not a player"] },
            },
            is_friendly = {
                label = L["Is Friendly"],
                info = OF_TARGET,
                say = { yes = L["Your target is friendly"], no = L["Your target is not friendly"] },
            },
            is_in_party = {
                label = L["Is in Your Party"],
                info = OF_TARGET,
                say = { yes = L["Your target is in your party"], no = L["Your target is not in your party"] },
            },
            is_in_raid = {
                label = L["Is in Your Raid"],
                info = OF_TARGET,
                say = { yes = L["Your target is in your raid"], no = L["Your target is not in your raid"] },
            },
            is_demon = {
                label = L["Is a Demon"],
                info = OF_TARGET,
                say = { yes = L["Your target is a demon"], no = L["Your target is not a demon"] },
            },
            is_undead = {
                label = L["Is Undead"],
                info = OF_TARGET,
                say = { yes = L["Your target is undead"], no = L["Your target is not undead"] },
            },
            creature_type = {
                label = L["Creature Type"],
                info = L["What your target is, as a word such as 'beast'; 'unknown' while the game hides it."],
            },
            class = { label = L["Class"], info = L["The class of your target, when it is a player."] },
            level = { label = L["Level"], info = L["The level of your target."] },
            adds = { label = L["Other Enemies"], info = L["How many enemies there are besides your target."] },
            npcid = { label = L["NPC ID"], info = L["The number the game knows this kind of enemy by."] },
            distance = {
                label = L["Distance"],
                info = L["About how many yards away your target is: the middle of the measured range."],
            },
            minR = { label = L["Nearest Distance"], info = L["Your target is at least this many yards away."] },
            maxR = { label = L["Farthest Distance"], info = L["Your target is at most this many yards away."] },
            time_to_die = DIES,
            real_ttd = DIES,
            true_ttd = DIES,
            ["health.pct"] = HEALTH_PCT,
            ["health.percent"] = HEALTH_PCT,
            ["health.current"] = HEALTH_NOW,
            ["health.max"] = HEALTH_MAX,
            health_pct = HEALTH_PCT,
            health_percent = HEALTH_PCT,
            health_current = HEALTH_NOW,
            health_max = HEALTH_MAX,
        },
        more = {
            ["^within%d+$"] = {
                label = L["Within %s"],
                info = L["Yes when your target is at most this many yards away, or when its distance is not known."],
                say = { yes = L["Your target is within %s yd"], no = L["Your target may be farther than %s yd"] },
            },
            ["^outside%d+$"] = {
                label = L["Outside %s"],
                info = L["Yes when your target is at least this many yards away, or when its distance is not known."],
                say = { yes = L["Your target is %s yd away or more"], no = L["Your target may be closer than %s yd"] },
            },
            ["^range%d+to%d+$"] = {
                label = L["From %s to %s Away"],
                info = L["Yes when your target is this many yards away, or when its distance is not known."],
                say = {
                    yes = L["Your target is %s to %s yd away"],
                    no = L["Your target may be closer than %s yd or farther than %s yd"],
                },
            },
            ["^time_to_pct_%d+$"] = {
                label = L["Time to %s%% Health"],
                info = L["The time until the health of your target falls this low, as estimated."],
            },
            ["^debuff%.[%w_]+%.[%w_]+$"] = {
                label = L["Effect on It"],
                info = L["An effect on your target, the same as Debuff."],
            },
        },
    },
    pet = {
        label = L["Pet"],
        info = L["Your pet, or one of your pets by its name."],
        fields = {
            up = PET_IS,
            exists = PET_IS,
            active = PET_IS,
            alive = {
                label = L["Alive"],
                info = L["Yes while your pet is out and alive."],
                say = { yes = L["Your pet is alive"], no = L["Your pet is not alive"] },
            },
            dead = {
                label = L["Dead"],
                info = L["Yes while your pet is dead."],
                say = { yes = L["Your pet is dead"], no = L["Your pet is not dead"] },
            },
            health_pct = HEALTH_PCT,
            health_percent = HEALTH_PCT,
            mana = { label = L["Mana"], info = L["The mana your pet has."] },
            rage = { label = L["Rage"], info = L["The rage your pet has."] },
            focus = { label = L["Pet Focus"], info = L["The focus your pet has."] },
            energy = { label = L["Energy"], info = L["The energy your pet has."] },
        },
        more = {
            ["^[%w_]+%.up$"] = ONE_PET,
            ["^[%w_]+%.active$"] = ONE_PET,
            ["^[%w_]+%.alive$"] = ONE_PET,
            ["^[%w_]+%.exists$"] = ONE_PET,
            ["^[%w_]+%.down$"] = {
                label = L["One Pet Is Not Out"],
                info = L["Yes while the pet of that name is not out."],
                say = flipped(SUMMON_OUT),
            },
            ["^[%w_]+%.remains$"] = {
                label = L["Time Left for One Pet"],
                info = L["The time until the pet of that name leaves."],
                say = LEFT,
                zero = flipped(SUMMON_OUT),
            },
            ["^[%w_]+%.count$"] = {
                label = L["Count of One Pet"],
                info = L["How many pets of that name are out."],
            },
        },
    },
    gcd = {
        label = L["Global Cooldown"],
        info = L["The short cooldown most abilities share."],
        example = "gcd.remains<=0", -- l10n: verbatim
        fields = {
            max = GCD_LENGTH,
            duration = GCD_LENGTH,
            remains = {
                label = L["Time Left"],
                info = L["The time until your global cooldown ends; 0 when it is over."],
                say = GCD_ENDS,
                zero = { yes = L["The global cooldown is over"], no = L["The global cooldown is not over"] },
            },
        },
        more = {
            ["^%l+$"] = {
                label = L["For This Entry"],
                info = L["How long the global cooldown of this entry's ability lasts."],
            },
        },
    },
    active_enemies = {
        label = L["Enemies"],
        info = L["How many enemies you fight now. The modes for one target count 1; AoE counts at least 3, or your specialization's own number."],
        example = "active_enemies>=3", -- l10n: verbatim
        say = ENEMIES,
    },
    time = {
        label = L["Combat Time"],
        info = L["The time since combat started; 0 out of combat."],
        example = "time>=5", -- l10n: verbatim
        say = FIGHT_RAN,
        zero = { yes = L["You are not in combat"], no = L["You are in combat"] },
    },
    fight_remains = {
        label = L["Fight Time Left"],
        info = L["The time until the fight ends, as estimated; a very high number while nothing is known."],
        example = "fight_remains>20", -- l10n: verbatim
        say = FIGHT_ENDS,
    },
    fight_remains_known = {
        label = L["Fight Time Left Known"],
        info = L["Yes when there is an estimate of when the fight ends."],
        say = { yes = L["It is known when the fight ends"], no = L["It is not known when the fight ends"] },
    },
    moving = {
        label = L["You Are Moving"],
        info = L["Yes while your character moves."],
        say = { yes = L["You are moving"], no = L["You are standing still"] },
    },
}

-- a resource's words; its own name is the caller's
local GUESS =
    { label = L["Amount"], info = L["The best guess of what you have now. The game hides most resources."], say = HAVE }
-- the lowest amount is what you have at least, the highest what you have at most; asked the other way round, only their
-- own names say it
local HAVE_LO, HAVE_HI = { [">"] = HAVE[">"], [">="] = HAVE[">="] }, { ["<"] = HAVE["<"], ["<="] = HAVE["<="] }
local PCT =
    { label = L["Percent"], info = L["The best guess of what you have, as a percentage of your maximum."], say = HAVE }
Docs.RESOURCE = {
    info = L["One of your resources. The game hides most of them, so there is a lowest, a highest and a best guess."],
    example = "energy.lo>=40", -- l10n: verbatim
    fields = {
        current = GUESS,
        lo = {
            label = L["Lowest Amount"],
            info = L["The least you can have now. Test this one before you spend, so the ability never comes up short."],
            say = HAVE_LO,
        },
        hi = {
            label = L["Highest Amount"],
            info = L["The most you can have now. Test this one before you gain, so nothing goes to waste."],
            say = HAVE_HI,
        },
        max = { label = L["Maximum"], info = L["The most you can hold."] },
        deficit = { label = L["Missing"], info = L["How much is missing to your maximum, by the best guess."] },
        regen = { label = L["Regeneration"], info = L["How much you regenerate per second."] },
        pct = PCT,
        percent = PCT,
        pct_lo = {
            label = L["Lowest Percent"],
            info = L["The least you can have now, as a percentage of your maximum."],
            say = HAVE_LO,
        },
        pct_hi = {
            label = L["Highest Percent"],
            info = L["The most you can have now, as a percentage of your maximum."],
            say = HAVE_HI,
        },
        deficit_pct = {
            label = L["Percent Missing"],
            info = L["How much is missing, as a percentage of your maximum."],
        },
        known = {
            label = L["Is Known"],
            info = L["Yes while its value can be read. Health counts as full while it cannot."],
            say = { yes = L["The value of %s is known"], no = L["The value of %s is not known"] },
        },
        time_to_max = { label = L["Time to Maximum"], info = L["The time until you are at your maximum."] },
    },
}
local TIME_TO = { label = L["Time to %s"], info = L["The time until you have this much."], type = "seconds" }

-- The core's own state names that no Register* call describes and NAMES has no row for, in the shape of a Register* call's
-- words (the caller adds them to what it looks names up in). The rest of what a priority can read shows as code.
local TOTEM = L["Totems"]
local function totem(label, info, yes, no, left, leftInfo)
    return { label = label, doc = info, type = "bool", say = { yes = yes, no = no } }, {
        label = left,
        doc = leftInfo,
        type = "seconds",
    }
end
local fire, fireLeft = totem(
    L["Fire Totem"],
    L["Yes while your fire totem stands."],
    L["Your fire totem is up"],
    L["Your fire totem is not up"],
    L["Fire Totem Time Left"],
    L["The time until your fire totem is gone."]
)
local earth, earthLeft = totem(
    L["Earth Totem"],
    L["Yes while your earth totem stands."],
    L["Your earth totem is up"],
    L["Your earth totem is not up"],
    L["Earth Totem Time Left"],
    L["The time until your earth totem is gone."]
)
local water, waterLeft = totem(
    L["Water Totem"],
    L["Yes while your water totem stands."],
    L["Your water totem is up"],
    L["Your water totem is not up"],
    L["Water Totem Time Left"],
    L["The time until your water totem is gone."]
)
local air, airLeft = totem(
    L["Air Totem"],
    L["Yes while your air totem stands."],
    L["Your air totem is up"],
    L["Your air totem is not up"],
    L["Air Totem Time Left"],
    L["The time until your air totem is gone."]
)
Docs.STATE = {
    totem = {
        label = TOTEM,
        doc = L["Your totems, one of each element."],
        category = TOTEM,
        fields = {
            ["fire.up"] = fire,
            ["fire.remains"] = fireLeft,
            ["earth.up"] = earth,
            ["earth.remains"] = earthLeft,
            ["water.up"] = water,
            ["water.remains"] = waterLeft,
            ["air.up"] = air,
            ["air.remains"] = airLeft,
        },
    },
    mainhand_speed = {
        label = L["Main Hand Speed"],
        doc = L["The time between two swings of your main hand."],
        category = L["Weapon Swings"],
        type = "seconds",
    },
    offhand_speed = {
        label = L["Off Hand Speed"],
        doc = L["The time between two swings of your off hand; 0 with no weapon there."],
        category = L["Weapon Swings"],
        type = "seconds",
    },
    channel_remains = {
        label = L["Channel Time Left"],
        doc = L["The time until your channel ends; 0 while you do not channel."],
        category = L["Casting"],
        type = "seconds",
    },
    -- SimC's bare names for what the entry's own ability leaves on its target; hidden: known, never offered (an entry
    -- without an ability has none)
    refreshable = {
        label = L["Own Effect Refreshable"],
        doc = L["Yes when the effect of this entry's ability is not up, or has less than 30 percent of its duration left."],
        category = L["Ability"],
        type = "bool",
        hidden = true,
    },
    remains = {
        label = L["Own Effect Time Left"],
        doc = L["The time until the effect of this entry's ability ends; 0 while it is not up."],
        category = L["Ability"],
        type = "seconds",
        hidden = true,
    },
    ticking = {
        label = L["Own Effect Is Up"],
        doc = L["Yes while the effect of this entry's ability is up."],
        category = L["Ability"],
        type = "bool",
        hidden = true,
    },
    -- and the rest of them (L2510)
    boss = {
        label = L["Is a Boss"],
        doc = L["Yes in a boss fight, and while your target is a boss."],
        type = "bool",
        hidden = true,
    },
    combat = {
        label = L["Combat"],
        doc = L["When combat started, on the game's clock; 0 out of combat."],
        type = "seconds",
        hidden = true,
    },
    level = { label = L["Level"], doc = L["Your level."], type = "count", hidden = true },
}
-- the entry's own ability without `action.` or `cooldown.` before the name: the same words
for space, names in pairs({
    action = "cast_regen cast_time charges_fractional cost crit_pct_current execute_remains execute_time executing "
        .. "in_flight in_flight_remains in_range tick_time ticks ticks_remain travel_time",
    cooldown = "charges full_recharge_time max_charges recharge_time time_to_max_charges",
    debuff = "duration",
}) do
    for name in names:gmatch("%S+") do
        local words = Docs.NS[space].fields[name]
        Docs.STATE[name] = {
            label = words.label,
            doc = words.info,
            category = L["Ability"],
            type = Condition.NAMES[space].fields[name].type,
            hidden = true,
        }
    end
end
for name, field in pairs({ cooldown_remains = "remains", cooldown_up = "up", cooldown_react = "up" }) do
    local words = Docs.NS.cooldown.fields[field]
    Docs.STATE[name] =
        { label = words.label, doc = words.info, type = Condition.NAMES.cooldown.fields[field].type, hidden = true }
end
Docs.STATE.time_to_die =
    { label = Docs.NS.fight_remains.label, doc = Docs.NS.fight_remains.info, type = "seconds", hidden = true }

-- Operators

local CONDITIONS, COMPARES, MATH = { "op:|", "op:!" }, { "op:!" }, { "op:+", "op:*", "op:<?" }
Docs.OP = {
    ["|"] = {
        label = L["Any Of"],
        info = L["One of the checks is enough. Checks joined with & count as one."],
        example = "active_enemies>=3|fight_remains<20", -- l10n: verbatim
        see = { "op:&", "op:!" },
    },
    ["&"] = {
        label = L["All Of"],
        info = L["Every check must be true."],
        example = "active_enemies=1&target.time_to_die>10", -- l10n: verbatim
        see = CONDITIONS,
    },
    ["!"] = {
        label = L["Not"],
        info = L["Turns a check around: true when it is false. Put brackets after it when the check starts with one."],
        example = "!moving",
        see = { "op:&", "op:|" },
    },
    ["^"] = {
        label = L["Only One Of"],
        info = L["True when exactly one of the two is true. Put brackets around both sides."],
        see = CONDITIONS,
    },
    ["="] = { label = L["Equal To"], info = L["True when both sides are the same."], see = { "op:!=" } },
    ["=="] = {
        label = L["Both True or Both False"],
        info = L["Compares yes with yes only, never two numbers. Use = to compare numbers."],
        see = { "op:=" },
    },
    ["!="] = { label = L["Not Equal To"], info = L["True when the two sides differ."], see = { "op:=" } },
    ["<"] = { label = L["Less Than"], info = L["True when the left side is smaller."], see = COMPARES },
    ["<="] = { label = L["At Most"], info = L["True when the left side is smaller or the same."], see = COMPARES },
    [">"] = { label = L["More Than"], info = L["True when the left side is larger."], see = COMPARES },
    [">="] = { label = L["At Least"], info = L["True when the left side is larger or the same."], see = COMPARES },
    ["+"] = { label = L["Plus"], info = L["Adds the two."], see = MATH },
    ["-"] = { label = L["Minus"], info = L["Takes the right side away from the left."], see = MATH },
    ["*"] = { label = L["Times"], info = L["Multiplies the two."], see = MATH },
    ["/"] = { label = L["Divided By"], info = L["Divides the left side by the right."], see = MATH },
    ["%"] = {
        label = L["Remainder"],
        info = L["What is left after dividing the left side by the right. It is not a percentage."],
        see = MATH,
    },
    ["<?"] = {
        label = L["Larger Of"],
        info = L["Gives the larger of the two. On its left the whole calculation counts, on its right only the next value."],
        see = { "op:>?" },
    },
    [">?"] = {
        label = L["Smaller Of"],
        info = L["Gives the smaller of the two. On its left the whole calculation counts, on its right only the next value."],
        see = { "op:<?" },
    },
    ["@"] = { label = L["Without Sign"], info = L["Makes a number below 0 count as one above it."], see = MATH },
}

-- Options: label, hint (what an empty box of it says), tip (its tooltip, and the info entry's one line), category (its header under Modifiers), details

local TARGETS, MOVEMENT, TIMING, CHANNELS = L["Target Swaps"], L["Movement"], L["Timing"], L["Channeled Spells"]
local BY_OPERATION = L["The operation decides what it can be."]
Docs.KEY = {
    enabled = { label = L["Enabled"], tip = L["When off, this entry is never recommended."] },
    action = { label = L["Ability"], tip = L["What this entry recommends."] },
    list_name = { label = L["Action List to Run"], tip = L["The action list this entry runs."] },
    strict = {
        label = L["Test Conditions Immediately"],
        tip = L["The conditions must hold now, not only later in the forecast."],
    },
    strict_if = {
        label = L["Additional Immediate Criteria"],
        tip = L["Tested first, and it must hold now. Only then are the conditions tested."],
    },
    var_name = {
        label = L["Variable Name"],
        tip = L["The name other entries read it by. Use lower case letters, digits and _."],
        example = "variable.name>0", -- l10n: verbatim
    },
    op = {
        label = L["Operation"],
        tip = L["What happens to the variable. It decides what Value can be."],
        choices = {
            set = { label = L["Set Value"], tip = L["Store the value."] },
            setif = {
                label = L["Set Value If..."],
                tip = L["Store the value when the conditions hold, else the other value."],
            },
            reset = {
                label = L["Reset to Default"],
                tip = L["Put the variable back to Value, or to Default when Value is empty."],
            },
            add = { label = L["Add Value"], tip = L["Add the value."] },
            sub = { label = L["Subtract Value"], tip = L["Take the value away."] },
            mul = { label = L["Multiply Value"], tip = L["Multiply by the value."] },
            div = { label = L["Divide Value"], tip = L["Divide by the value."] },
            mod = { label = L["Modulo of Value"], tip = L["Keep the remainder after dividing by the value."] },
            pow = { label = L["Raise Value to X Power"], tip = L["Raise to the power of the value."] },
            min = { label = L["Minimum of Values"], tip = L["Keep the smaller of the two."] },
            max = { label = L["Maximum of Values"], tip = L["Keep the larger of the two."] },
            floor = { label = L["Floor of Value"], tip = L["Round down. Uses no value."] },
            ceil = { label = L["Ceiling of Value"], tip = L["Round up. Uses no value."] },
        },
    },
    value = { label = L["Value"], tip = L["The value to store or to calculate with."], details = BY_OPERATION },
    value_else = {
        label = L["Value when Conditions are Not Met"],
        tip = L["Used instead of Value when the conditions do not hold."],
        details = BY_OPERATION,
    },
    default = {
        label = L["Default"],
        tip = L["Used when Value is empty."],
        details = BY_OPERATION,
    },
    for_next = {
        label = L["Pool for Next Entry"],
        tip = L["Wait until you can afford the next entry, instead of moving on to cheaper ones."],
    },
    extra_amount = {
        label = L["Extra Pooling"],
        tip = L["Save up this much more than the next entry costs."],
    },
    sec = { label = L["Wait Time"], tip = L["How long to wait, in seconds."] },
    potion = { label = L["Potion"], tip = L["The potion to use."] },
    buff_name = { label = L["Buff Name"], tip = L["The buff to remove."] },
    action_name = { label = L["Action Name"], tip = L["The channel to stop."] },
    window_name = { label = L["Window Name"], tip = L["The rotation window to open or close."] },
    criteria = {
        label = L["Conditions"],
        tip = L["When this entry may be recommended. Empty means always."],
        details = L["The entry you can use soonest is recommended. When two are ready together, the upper one is."],
        see = { "op:&", "op:|", "op:!" },
    },
    cycle_targets = {
        label = L["Cycle Targets"],
        category = TARGETS,
        tip = L["Recommend a swap when your target has the ability's effect and another enemy does not."],
    },
    max_cycle_targets = {
        label = L["Max Cycle Targets"],
        category = TARGETS,
        tip = L["Stop swapping once this many enemies have the effect."],
        see = { "key:cycle_targets" },
    },
    target_if = {
        label = L["Target Condition"],
        category = TARGETS,
        tip = L["Which enemy this entry is for. If your current target meets this, the entry is for it. If not, but another enemy does, Hekili suggests a target swap. Otherwise the entry is skipped.\n\nVery little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, whether it is a boss, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control."],
        details = L["Target swaps need Allow Target Swaps and enemy nameplates. Health and time to die are known for up to four other enemies, time to die only after 10 to 25 seconds. If this entry asks for one that is not known, it suggests no swap.\n\nHekili remembers your debuffs, it cannot see them on other enemies. It misses one from an area spell on an enemy you never targeted, and in dungeons it forgets an enemy whose nameplate disappears. It may then suggest a swap to an enemy that still has your debuff."],
        example = "target.health.pct<=20", -- l10n: verbatim
    },
    other_target = {
        label = L["Other Target Only"],
        category = TARGETS,
        tip = L["Recommend this only for another enemy, never for your current target."],
    },
    cycle_aura = {
        label = L["Cycle Aura"],
        category = TARGETS,
        tip = L["Swap to a target without this effect, instead of the ability's own."],
    },
    enable_moving = {
        label = L["Check Movement"],
        category = MOVEMENT,
        tip = L["Recommend this only while your movement matches the setting below it."],
    },
    moving = {
        label = L["Movement"],
        category = MOVEMENT,
        tip = L["Whether you must move or stand still for this entry."],
        choices = {
            [1] = { label = L["Moving"], tip = L["Only while you move."] },
            [0] = { label = L["Stationary"], tip = L["Only while you stand still."] },
        },
    },
    use_off_gcd = {
        label = L["Use Off GCD"],
        category = TIMING,
        tip = L["Can be recommended while the global cooldown runs."],
    },
    use_while_casting = {
        label = L["Use While Casting"],
        category = TIMING,
        tip = L["Can be recommended while you cast."],
        details = L["Only an instant ability can. One with a cast time still waits for your cast to end."],
    },
    only_cwc = {
        label = L["During Channel"],
        category = CHANNELS,
        tip = L["Only while you channel, and only for an ability that can be used during a channel."],
    },
    line_cd = {
        label = L["Entry Cooldown"],
        category = TIMING,
        tip = L["After you use the ability in combat, wait this long before this entry recommends it again."],
    },
    sync = {
        label = L["Sync With"],
        category = TIMING,
        tip = L["Wait until this ability is ready too."],
    },
    max_energy = {
        label = L["Max Energy"],
        category = TIMING,
        tip = L["Wait until you have enough energy for the ability's full bonus."],
    },
    focus = {
        label = L["Focus Tier"],
        category = L["Timeline"],
        tip = L["Lets the entry take the Now circle of the Timeline style early. 1 goes first; 0 is off."],
    },
    chain = {
        label = L["Chain Channel"],
        category = CHANNELS,
        tip = L["Recommend it again once only its last tick is left, instead of after it ends."],
    },
    early_chain_if = {
        label = L["Early Chain Condition"],
        category = CHANNELS,
        tip = L["While this holds, the channel may start again at any tick, not only the last."],
    },
    interrupt = {
        label = L["Interrupt Channel"],
        category = CHANNELS,
        tip = L["Another entry may stop this channel at a tick."],
    },
    interrupt_if = {
        label = L["Interrupt Condition"],
        category = CHANNELS,
        tip = L["Another entry may stop this channel at a tick, or when the global cooldown ends, while this holds."],
    },
    interrupt_immediate = {
        label = L["Interrupt at Once"],
        category = CHANNELS,
        tip = L["Stop the channel as soon as the condition holds, without waiting for a tick."],
        see = { "key:interrupt_if" },
    },
    interrupt_global = {
        label = L["Any Entry Interrupts"],
        category = CHANNELS,
        tip = L["Any entry above it in the whole priority may stop this channel at once. No effect beside Interrupt Condition, or while Interrupt Channel holds."],
    },
    label = { label = L["Label"], tip = L["Text on the recommendation, while its condition holds."] },
    label_if = { label = L["Label Condition"], tip = L["The label shows only while this is true. Empty means always."] },
    icon = {
        label = L["Icon"],
        tip = L["Shown instead of the ability's own icon, while its condition holds: a texture file ID or a path."],
        hint = L["Spell, spell:ID, item:ID or file ID"],
    },
    icon_if = { label = L["Icon Condition"], tip = L["The icon shows only while this is true. Empty means always."] },
    caption = { label = L["Caption"], tip = L["A short text on the icon, up to 20 characters."] },
    description = {
        label = L["Description"],
        tip = L["Shown when you pause and point at the icon."],
        hint = L["Shown when you pause and point at the icon."],
    },
}

Docs.TYPE = {
    use = { label = L["Use Ability"], info = L["Recommends an ability or an item when its conditions hold."] },
    call_action_list = {
        label = L["Call Action List"],
        info = L["Goes through another action list, then goes on here, unless something in it can be used at once."],
    },
    run_action_list = {
        label = L["Run Action List"],
        info = L["Goes through another action list and does not come back. The entries below are skipped."],
    },
    variable = {
        label = L["Set Variable"],
        info = L["Works out a value that other entries can use in their conditions."],
    },
    pool_resource = {
        label = L["Pool Resource"],
        info = L["Holds back the entries below it to save up a resource, while its conditions hold."],
    },
    wait = { label = L["Wait"], info = L["Recommends nothing for a moment, then goes on."] },
    potion = { label = L["Use Potion"], info = L["Recommends the potion you choose."] },
    cancel_buff = { label = L["Cancel Buff"], info = L["Recommends that you remove one of your buffs."] },
    cancel_action = {
        label = L["Cancel Action"],
        info = L["Lets the entries below stop the channel you name."],
    },
    open_window = {
        label = L["Open Window"],
        info = L["Opens a rotation window, so that entries can test whether it is open."],
    },
    close_window = { label = L["Close Window"], info = L["Closes a rotation window before its time is up."] },
    other = {
        label = L["Other"],
        info = L["A line such as a sequence. Only its conditions can be changed here. Change the rest in the text of the priority."],
    },
}

-- What a value is, and what it is counted in
Docs.VALUE = {
    bool = L["Yes/No"],
    number = L["Number"],
    count = L["Whole Number"],
    seconds = L["Seconds"],
    percent = L["Percent"],
    text = L["Text"],
}
Docs.UNIT = {
    seconds = L["In seconds."],
    targets = L["Counts targets."],
    ["resource amount"] = L["In points of the resource."],
}
Docs.GROUP = {
    all = L["All of these are true:"],
    any = L["Any of these is true:"],
    none = L["None of these is true:"],
    notall = L["Not all of these are true:"],
    implied = L["(automatic group)"],
    empty = L["Always"],
}

-- Issues

-- the ranges a restriction can ask for: a sentence, and the same said of a value now
local MUST = {
    any = L["Must be a number."],
    whole = L["Must be a whole number."],
    min = L["Must be a number of %s or more."],
    over = L["Must be a number over %s."],
    max = L["Must be a number of %s or less."],
    between = L["Must be a number from %s to %s."],
    whole_min = L["Must be a whole number of %s or more."],
    whole_over = L["Must be a whole number over %s."],
    whole_max = L["Must be a whole number of %s or less."],
    whole_between = L["Must be a whole number from %s to %s."],
}
local NOW = {
    any = L["Now %s: must be a whole number to have an effect."],
    min = L["Now %s: must be %s or more to have an effect."],
    over = L["Now %s: must be over %s to have an effect."],
    max = L["Now %s: must be %s or less to have an effect."],
    between = L["Now %s: must be from %s to %s to have an effect."],
}
-- one line per code; its slots are the args named after it. A word of `args` that has a list picks the line by it.
Docs.ISSUE = {
    missing_check = { L["A check is missing before %s."], "before" },
    missing_end = { L["A check is missing at the end."] },
    -- the editor's, for a value's box (ConditionModel InValue)
    number = { L["A number is missing."] },
    number_after = { L["A number is missing after %s."], "after" },
    number_before = { L["A number is missing before %s."], "before" },
    missing_operator = { L["Something is missing before %s. Join two checks with & or |."], "text" },
    missing_close = { L["This bracket is never closed. Add ) where it ends."] },
    extra_close = { L["This bracket closes nothing. Remove it, or add ( before it."] },
    missing_brackets = { L["Hekili cannot read %s here. Put the part it belongs to in brackets."], "text" },
    word_not = { L["Hekili cannot read this 'not'. Write ! and put the check in brackets."] },
    unknown_text = { L["Hekili cannot read %s. Remove it."], "text" },
    unknown_name = { L["Unknown name here: %s. Check its spelling."], "name" },
    not_bracket = { L["The Not belongs to the bracket alone here. Put the whole check in brackets."] },
    not_compare = { L["The Not belongs to the name alone here. Put the whole check in brackets."] },
    double_equals = { L["== never compares two numbers. Use = instead."] },
    yes_no_equals = { L["A yes/no never equals a number. Use the name alone, or ! before it."] },
    number_as_yes = { L["This calculation is always true here, also when it is 0. Compare it with a number."] },
    xor_mixed = { L["^ beside other operators is not read as it looks. Put each side in brackets."] },
    not_number = { MUST.any },
    not_whole = { MUST.whole },
    range = { MUST.any }, -- by its range, below
    range_now = { NOW.any },
    operator_not_allowed = { L["%s is not allowed here."], "op" },
    name_not_allowed = { L["%s is not allowed here."], "name" },
    unclosed = { L["A bracket is never closed in this entry. Add ) where it ends."] },
    focus = { L["Focus Tier must be a whole number of 0 or more, not %s."], "value" },
    -- a priority's own (its editor finds them)
    unknown_list = { L["There is no action list %s."], "name" },
    unused_list = { L["No entry runs the action list %s."], "name" },
    not_taken = { L["Import switches this entry off. Take these out of its text: %s."], "names" },
    window_if = { L["A rotation window takes no conditions. With them it stops working when you press Accept."] },
    no_window = { L["Import switches this entry off: no entry sets up the rotation window %s."], "name" },
    caption_long = { L["Caption text should be 20 characters or less."] },
    missing_value = { L["Choose something for %s."], "name" },
    -- a line of its text that Import would pass over
    no_entry = { L["This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability."] },
    -- an entry Import takes as it is, without its word or without an ability
    skipped = { L["Hekili does not know this and skips it."] },
    no_action = { L["An ability is missing after the =."] },
    -- the name of a new action list (Apl.NameFault)
    short = { L["Too short"] },
    characters = { L["Letters, digits and _ only"] },
    taken = { L["Name already used"] },
    window_twice = { L["Only one entry can set up the rotation window %s."], "name" },
    no_icon = { L["No icon found. The ability's own icon is shown."] },
    -- a Target Condition (Apl.TargetIssues)
    target_unread = {
        L["Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."],
    },
    no_compare = { L["This Target Condition has no effect: Hekili cannot compare enemies."] },
    never_swaps_for = {
        L["This entry never suggests a target swap: Hekili cannot check %s for another enemy."],
        "name",
    },
    never_swaps = {
        L["This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy."],
    },
    health_step = { L["Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."] },
}

-- Functions

-- `s` with its slots filled from args = { { text, kind, key }, ... } and its |4one:many; decided by `one`: the text, and
-- the zones of the args that have a kind
local function fill(s, args, one)
    s = s:gsub("|4([^:;]*):([^;]*);", one and "%1" or "%2")
    local out, spans, len, pos, n = {}, {}, 0, 1, 0
    local function put(t)
        insert(out, t)
        len = len + #t
    end
    while true do
        local from, to, index, kind = s:find("%%(%d*)%$?([s%%])", pos)
        if not from then
            break
        end
        put(s:sub(pos, from - 1))
        pos = to + 1
        if kind == "%" then
            put("%")
        else
            n = n + 1
            local a = args[tonumber(index) or n] or { text = "?" }
            if a.kind then
                insert(spans, { from = len + 1, to = len + #a.text, kind = a.kind, key = a.key })
            end
            put(a.text)
        end
    end
    put(s:sub(pos))
    return concat(out), spans
end

local function plain(...)
    local args = {}
    for i, v in ipairs({ ... }) do
        args[i] = { text = tostring(v) }
    end
    return args
end

-- the words of a field in `list` / `more`, and what its pattern holds (numbers, or a name) as extra slots
local function fieldWords(doc, field)
    local f = doc.fields and doc.fields[field]
    if f then
        return f, {}
    end
    for pattern, d in pairs(doc.more or {}) do
        if field:find(pattern) then
            local held = {}
            if d.object then
                held[1] = field:match("%.([%w_]+)$")
            elseif field:find("%.") then
                held[1] = field:match("^([%w_]+)%.")
            else
                for v in field:gmatch("%d+") do
                    insert(held, v)
                end
            end
            return d, held
        end
    end
end

-- What a name is, through the contract's rows and the caller's lookup: { d (its words; nil: nobody describes it), type,
-- args (the objects its sentences name), of (what a field belongs to), label, item, kind (the topic of the whole name), field }
local function resolve(key, name, names)
    local function get(kind, k)
        return names and k and names.get(kind, k) or nil
    end
    local space, object, field = name.namespace, name.object, name.field
    local row, doc = Condition.NAMES[space], Docs.NS[space]
    local r = { args = {}, field = field }
    if row then
        if object then
            r.item = get(row.object, object)
            r.args[1] = { text = r.item and r.item.label or object, kind = "name", key = "obj:" .. key }
            r.of = r.args[1]
        end
        r.ns = doc
        local back = row.index and key:match("^[%w_]+%.(%d+)%.")
        if back and back ~= "1" then
            return r -- shortcut: only the last cast has a sentence; add the older ones when a priority reads them
        elseif doc.self and not (r.item and r.item.label) then -- its key alone, as the player wrote it
            r.args[1].text = space == "variable" and object or key
            r.args[1].kind = "code"
        end
        if not field then
            r.d, r.type = doc, row.type or r.item and r.item.type
            return r
        end
        local d, held = fieldWords(doc, field)
        r.d = d
        for pattern, t in pairs(row.more or {}) do
            r.type = r.type or field:find(pattern) and t.type
        end
        r.type = row.fields and row.fields[field] and row.fields[field].type or r.type
        for _, v in ipairs(held or {}) do
            local item = d.object and get(d.object, v)
            insert(r.args, item and { text = item.label or v, kind = "name" } or { text = v })
        end
        r.held = held
        return r
    end
    local pool = get("resource", space)
    if pool then
        r.ns, r.item = Docs.RESOURCE, pool
        r.args[1] = { text = pool.label or space, kind = "name", key = "ns:" .. key }
        r.of = r.args[1]
        local f = field or "current"
        r.d = Docs.RESOURCE.fields[f]
        r.type = Condition.RESOURCE[f] and Condition.RESOURCE[f].type
        local to = f:match("^time_to_(%d+)$")
        if to then
            r.d, r.type, r.held = TIME_TO, "seconds", { to }
        end
        return r
    end
    local d = get("scalar", key) or get("table", space) or Docs.STATE[key] or Docs.STATE[space]
    if d and field and d.fields then
        r.ns, d = d, d.fields[field]
    end
    r.d, r.type = d, d and d.type
    return r
end

-- r's words for an item, when its object is one and they differ
local function asItem(r)
    if r.d and r.d.item and r.item and (r.item.label or ""):find("{item:", 1, true) then
        r.d = r.d.item
    end
    return r
end

local function labelOf(r)
    local label = r.d and r.d.label
    return label and (fill(label, plain((r.held or {})[1] or "", (r.held or {})[2] or "")))
end

-- a check's right side: { text, kind, key }, and whether it is the number 1. `item`: the left side's; a choice of a
-- setting reads as the setting's own label for it
local function valueOf(v, type_, names, item)
    for _, c in ipairs(item and item.choices or {}) do
        if c.write == v:gsub('"', "'") then
            return { text = c.text, kind = "name" }
        end
    end
    local n = tonumber(v)
    if n then
        if type_ == "seconds" then
            v = fill(L["%s sec"], plain(v))
        elseif type_ == "percent" then
            v = v .. "%"
        end
        return { text = v }, n == 1
    end
    local read = Condition.Parse(v)
    local only = read and #read.root.items == 1 and read.root.items[1]
    if only and only.key and not only.op and not only.negated and v:find("^[%w_%.]+$") then
        local r = resolve(v, only.name, names)
        if r.ns and r.ns.self then
            return { text = r.args[1].text, kind = r.args[1].kind, key = r.args[1].key }
        elseif r.d and not only.name.field and labelOf(r) then
            return { text = labelOf(r), kind = "name", key = "kw:" .. v }
        end
    end
    return { text = v, kind = "code" }
end

-- one check's sentence, its Not folded in: text, spans, fallback
local function sentence(check, negated, names)
    local code = check.raw or (check.key .. (check.op or "") .. (check.value or ""))
    local compares = check.op and FLIP[check.op]
    if check.raw or check.op and not compares then -- a check with no such shape, or a calculation: its value
        if tonumber(code) and not negated then -- a bare number, as a variable's value
            return code, { { from = 1, to = #code, kind = "code" } }, true
        end
        local _, makes = Condition.Check(code, nil, names)
        local text, spans
        if makes == "number" then
            text, spans =
                fill(negated and PLAIN["="] or L["The value of %s"], { { text = code, kind = "code" }, { text = "0" } })
        else
            text, spans = fill(negated and PLAIN.no or PLAIN.yes, { { text = code, kind = "code" } })
        end
        return text, spans, true
    end
    local r = asItem(resolve(check.key, check.name, names))
    local d, args, say = r.d, r.args, nil
    if not d then
        args, say = { { text = check.key, kind = "code" } }, PLAIN
    end
    if not compares then
        if r.type and r.type ~= "bool" and r.type ~= "unknown" and r.type ~= "text" then -- a number alone
            local text, spans = fill(
                negated and PLAIN["="] or L["The value of %s"],
                { { text = check.key, kind = "code" }, { text = "0" } }
            )
            return text, spans
        end
        say = say or d.say and d.say.yes and d.say
        if not say then
            args, say = { { text = labelOf(r) or check.key, kind = "name", key = "kw:" .. check.key } }, PLAIN
        end
        local text, spans = fill(negated and say.no or say.yes, args)
        return text, spans, not d or nil
    end
    local op = negated and FLIP[check.op] or check.op
    local number = tonumber(check.value)
    if number == 0 and d and d.zero and (op == "=" or op == "<=" or op == "!=" or op == ">") then
        return fill((op == "=" or op == "<=") and d.zero.yes or d.zero.no, args)
    end
    local value, one = valueOf(check.value, r.type, names, r.item)
    -- PLAIN names the value itself; the other sentences need a plain number to read well
    say = say or d.say and d.say[op] and (number or d.say[op] == PLAIN[op]) and d.say
    if not say then
        local label =
            { text = labelOf(r) or check.key, kind = "name", key = (r.field and "field:" or "kw:") .. check.key }
        local of = r.of or r.field and Condition.NAMES[check.name.namespace] and { text = r.ns.label }
        args, say = of and { of, label } or { label }, of and FIELD or PLAIN
    end
    local all = {}
    for _, a in ipairs(args) do
        insert(all, a)
    end
    insert(all, value)
    local text, spans = fill(say[op], all, one)
    return text, spans, not d or nil
end

-- A condition's tree as its sentence rows, top to bottom (Row, above); a new list on each call. names: the caller's
-- lookup, names.get( kind, key ) (nil: every name shows as it is written). One check alone has no header.
function Docs.Describe(tree, names)
    local rows = {}
    local function add(node, depth, flip)
        local negated = node.negated ~= (flip or false)
        local row = { id = node.id, depth = depth, expr = Condition.Render(tree, node.id) }
        insert(rows, row)
        if node.kind == "check" then
            row.group, row.implied = false, false
            row.text, row.spans, row.fallback = sentence(node, negated, names)
            return
        end
        row.group, row.implied = true, node.implied
        local g = Docs.GROUP
        row.text = node.any and (negated and g.none or g.any) or negated and g.notall or g.all
        for _, item in ipairs(node.items) do
            add(item, depth + 1)
        end
    end
    local root = tree.root
    if #root.items == 0 then
        return { { id = root.id, depth = 0, group = false, implied = false, text = Docs.GROUP.empty, expr = "" } }
    elseif #root.items == 1 and root.items[1].kind == "check" then
        add(root.items[1], 0, root.negated)
        if root.negated then
            rows[1].expr = Condition.Render(tree) -- its text has the Not its sentence says
        end
    else
        add(root, 0)
    end
    return rows
end

-- which line a range is said with, and its numbers. whole: "whole_" for a whole number's
local function range(a, whole)
    if a.min and a.max then
        return whole .. "between", { a.min, a.max }
    elseif a.min then
        return whole .. (a.minOpen and "over" or "min"), { a.min }
    elseif a.max then
        return whole .. "max", { a.max }
    end
    return whole ~= "" and "whole" or "any", {}
end

-- An issue's one line (code design 3.5); a code with no row shows itself
function Docs.IssueText(issue)
    local args, row = issue.args or {}, Docs.ISSUE[issue.code]
    if not row then
        return issue.code
    elseif issue.code == "range" then
        local which, n = range(args, args.whole and "whole_" or "")
        return (fill(MUST[which], plain(n[1], n[2])))
    elseif issue.code == "range_now" then
        local which, n = range(args, "")
        return (fill(NOW[which], plain(args.value, n[1], n[2])))
    end
    return (fill(row[1], plain(row[2] and (args[row[2]] or issue[row[2]]) or "")))
end

-- What a field accepts (code design 3.4), for its tooltip: nil is a yes/no condition
function Docs.RestrictText(restrict)
    if not restrict or restrict.resultType == "boolean" then
        return L["A yes/no condition."]
    elseif restrict.resultType == "value" then
        return L["A number or a yes/no."]
    end
    local which, n = range(restrict, restrict.resultType == "integer" and "whole_" or "")
    local text = fill(MUST[which], plain(n[1], n[2]))
    return Docs.UNIT[restrict.unit] and text .. " " .. Docs.UNIT[restrict.unit] or text
end

-- The kinds of topic, by the word before the `:`
local KIND = {
    ns = L["Category"],
    field = L["Property"],
    kw = L["Keyword"],
    op = L["Operator"],
    key = L["Option"],
    type = L["Entry Type"],
}

-- A topic's info entry (tooltip, hint and info window; research 17.2), or nil when nobody describes it:
--   "ns:" | "obj:" | "field:" | "kw:" .. a whole keyword ("field:buff.<name>.up"), "op:" .. a symbol, "key:" .. an
--   option's key, "type:" .. an entry type
-- { title, kind, summary, details, example, see, type, spell, item }. An object's own text is the client's
-- tooltip, by its spell or item.
function Docs.Info(topic, names)
    local what, key = topic:match("^(%l+):(.+)$")
    if not what then
        return nil
    end
    local d = what == "op" and Docs.OP[key]
        or what == "key" and Docs.KEY[key]
        or what == "type" and Docs.TYPE[key]
        or nil
    if d then
        return {
            title = d.label,
            kind = KIND[what],
            summary = d.info or d.tip,
            details = d.details,
            example = d.example,
            see = d.see,
        }
    elseif what == "op" or what == "key" or what == "type" then
        return nil
    end
    local read = Condition.Parse(key)
    local check = read and #read.root.items == 1 and read.root.items[1]
    if not check or not check.key or check.op then
        return nil
    end
    local name = check.name
    local r = asItem(resolve(key, name, names))
    local function entry(title, words)
        local doc = words.info or words.doc
        local more = type(doc) == "table" and doc or words
        local see = {}
        for _, t in ipairs(more.see or {}) do
            insert(see, t)
        end
        for _, t in ipairs({ "ns", "obj", "field" }) do -- the keyword's other parts
            if t ~= what and what ~= "kw" and (t ~= "obj" or name.object) and (t ~= "field" or name.field) then
                if t ~= "field" or r.d then
                    insert(see, t .. ":" .. key)
                end
            end
        end
        return {
            title = title,
            kind = KIND[what],
            summary = type(doc) == "table" and doc.summary or doc,
            details = more.details,
            example = more.example,
            see = see,
        }
    end
    if what == "obj" then
        if not name.object then
            return nil
        end
        local label = r.item and r.item.label or name.object
        local e = entry(label, r.item or {})
        e.kind = r.ns.label
        e.spell, e.item = tonumber(label:match("{spell:(%d+)}")), tonumber(label:match("{item:(%d+)}"))
        return e
    elseif what == "ns" then
        local words = r.ns or r.d
        return words and entry(words.label or r.item and r.item.label or name.namespace, words)
    elseif not r.d or what == "field" and not name.field then
        return nil
    end
    local e = entry(labelOf(r) or key, r.d)
    e.type = Docs.VALUE[r.type]
    return e
end
