-- tests/Forever/helpers/border.lua (BEVEL): what a kit border ( K.NewBorder ) shows, read from its pieces and not from its own notes.
local M = {}

--- The colour token its pieces have: "line" (no state), "quiet" (off), one of the theme's; nil while it is hidden. Raises for a
--- border that is no picture, or whose pieces differ.
function M.token(K, PF, border)
    local seen, look = nil, K.Theme.border
    for i = 1, #border do
        local t = border[i]
        assert(not PF.LastCall(t, "SetColorTexture"), "a border of one colour")
        if t:IsShown() then
            local c, token = PF.VertexColor(t), nil
            for name, rgb in pairs(K.Theme.color) do
                token = rgb[1] == c[1] and rgb[2] == c[2] and rgb[3] == c[3] and name or token
            end
            if not token and c[1] == c[2] and c[2] == c[3] then
                token = c[1] == look.plain and "line" or c[1] == look.plain * look.quiet and "quiet" or nil
            end
            assert(token and (not seen or seen == token), "a piece of the border in a colour of its own")
            seen = token
        end
    end
    return seen
end

return M
