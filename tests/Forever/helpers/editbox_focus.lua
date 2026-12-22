-- A focus model for one AceGUI EditBox widget's frame: the headless stub's SetText / ClearFocus / IsVisible do
-- nothing. The scripts it fires are the frame's real ones (the stock widget's and any hook). Text set before this
-- call is not kept: call it before setting the value under test.
return function(box)
    local eb = box.editbox
    local f = { eb = eb, visible = true, focused = false }
    local value = ""
    function eb.SetText(_, t)
        value = tostring(t)
    end
    function eb.GetText()
        return value
    end
    local function run(script, ...)
        local fn = eb:GetScript(script)
        if fn then
            fn(eb, ...)
        end
    end
    function eb.IsVisible()
        return f.visible
    end
    function eb.ClearFocus()
        if f.focused then
            f.focused = false
            run("OnEditFocusLost")
        end
    end
    function f.type(text)
        f.focused = true
        run("OnEditFocusGained")
        eb:SetText(text)
        run("OnTextChanged", true)
    end
    function f.leave()
        eb:ClearFocus()
    end
    function f.enter()
        run("OnEnterPressed")
    end
    function f.escape()
        run("OnEscapePressed")
    end
    return f
end
