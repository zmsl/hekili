-- tests/Forever/helpers/spell_tokens.lua (lane SET-G 2B): a setting's text as the player reads it. A label, tooltip or
-- card title writes a spell as the kit's {spell:id} token; the client draws its icon and name in the player's
-- language. For the length and punctuation rules (a label is a short noun phrase) the token is read as that client
-- name, from tests/Forever/fixtures/spell_client_names.lua (every id a token holds is in it: spell_tokens_spec).
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")

local M = { NAMES = NAMES }

--- `text` with each {spell:id} as the client's name of that spell in `loc` (default enUS); an id the fixture lacks
--- raises, so a new token cannot dodge the rules.
function M.shown(text, loc)
    return (
        text:gsub("{spell:(%d+)}", function(id)
            local n = NAMES[tonumber(id)]
            assert(n, "tests/Forever/fixtures/spell_client_names.lua has no names for {spell:" .. id .. "}")
            return n[loc or "enUS"]
        end)
    )
end

return M
