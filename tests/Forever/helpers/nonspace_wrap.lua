-- tests/Forever/helpers/nonspace_wrap.lua: SetNonSpaceWrap for the harness's text model `W`: a word longer than its line
-- goes on in the next one. The harness knows spaces only and cuts such a word, as the client does without the call.
return function(W)
    W.set("SetNonSpaceWrap", function(fs, on)
        rawset(fs, "__anywhere", on or nil)
    end)
    local high, cut = W.methods.GetStringHeight, W.methods.IsTruncated
    W.set("GetStringHeight", function(fs)
        local w = rawget(fs, "__anywhere") and rawget(fs, "__w")
        local lines = w and math.ceil(fs:GetUnboundedStringWidth() / w) or 0
        return math.max(high(fs), lines * W.lineH)
    end)
    W.set("IsTruncated", function(fs)
        return not rawget(fs, "__anywhere") and cut(fs)
    end)
end
