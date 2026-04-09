local ITEMS = {
    {name="Keyboard", input="keyboard"},
    {name="Channel Pressure", input="value", min=0, max=127},
    {name="Mod Wheel", input="value", min=0, max=127},
    {name="Pitch Bend", input="value", min=0, max=16384},
    {name="Expression", input="value", min=0, max=127},
    {name="Breath", input="value", min=0, max=127},
    {name="Damper Pedal", input="value", min=0, max=127},    
}

for i=0,127 do
    local item_name="MIDI CC " .. i
    table.insert(ITEMS,{name=item_name,input="value",output="value",min=0,max=127})
end

local INPUTS = {
    {pattern="e? xx yy", name="Pitch Bend", value="y*128 + x"},
    {pattern="b? 01 xx", name="Mod Wheel"},
    {pattern="b? 0b xx", name="Expression"},
    {pattern="b? 02 xx", name="Breath"},
    {pattern="d? xx", name="Channel Pressure"},
    {pattern="b? 40 xx", name="Damper Pedal"},
    {pattern="<100x>? yy zz", name="Keyboard"},    
}

for i=0,127 do
    local pattern_data = "b? " .. string.format("%02x", i) .. " xx"
    local item_name = "MIDI CC " .. i
    table.insert(INPUTS, { pattern = pattern_data, name = item_name })
end