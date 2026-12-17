-- tests/Forever/helpers/spell_tokens.lua (lane SET-G 2B): a setting's text as the player reads it. A label, tooltip or
-- card title writes a spell as the kit's {spell:id} token; the client draws its icon and name in the player's
-- language. For the length and punctuation rules (a label is a short noun phrase) the token is read as that client
-- name, from tests/Forever/fixtures/spell_client_names.lua (every id a token holds is in it: spell_tokens_spec).
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")
-- (ROGUE-112) an {item:id} token too (the kit draws both, UI/Kit/Tokens.lua), from its own fixture
local ITEMS = dofile("tests/Forever/fixtures/item_client_names.lua")

local M = { NAMES = NAMES, ITEMS = ITEMS }

--- `text` with each {spell:id} / {item:id} as the client's name of it in `loc` (default enUS); an id the fixtures lack
--- raises, so a new token cannot dodge the rules.
function M.shown(text, loc)
    return (
        text:gsub("{(%a+):(%d+)}", function(kind, id)
            local t = kind == "item" and ITEMS or NAMES
            local n = t[tonumber(id)]
            assert(
                n,
                "tests/Forever/fixtures/" .. kind .. "_client_names.lua has no names for {" .. kind .. ":" .. id .. "}"
            )
            return n[loc or "enUS"]
        end)
    )
end

return M
