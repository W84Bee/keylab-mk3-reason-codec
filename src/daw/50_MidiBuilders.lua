local function make_screen_event(page, line1, line2, icon, colortype1, color1, colortype2, color2)
	line1 = line1 or ""
	line2 = line2 or ""
	colortype1 = colortype1 or 1
	colortype2 = colortype2 or 1
	color1 = color1 or COLOR.WHITE
	color2 = color2 or COLOR.WHITE

	local a1 = string_to_hex_bytes(line1)
	local a2 = string_to_hex_bytes(line2)

	local msg =
		"f0 00 20 6b 7f 42 " ..
		"00 02 04 " ..
		string.format("%02x ", page) ..
		"00 " .. a1 .. " 00 " ..
		"01 " .. string.format("%02x", colortype1) .. " 00 " ..
		"02 " .. string.format("%02x %02x %02x", color1[1], color1[2], color1[3]) .. " 00 " ..
		"03 " .. a2 .. " 00 " ..
		"04 " .. string.format("%02x", colortype2) .. " 00 " ..
		"05 " .. string.format("%02x %02x %02x", color2[1], color2[2], color2[3]) .. " 00 "

	if icon ~= nil then
		msg = msg .. "06 " .. string.format("%02x", icon) .. " 00 "
	end

	return remote.make_midi(msg .. "f7")
end

local function make_screen_icon_event(line1, line2, icon, colortype1, color1, colortype2, color2)
	return make_screen_event(0x10, line1, line2, icon, colortype1, color1, colortype2, color2)
end

local function make_led_event(led_id, r, g, b)
	return remote.make_midi(string.format(
		"f0 00 20 6b 7f 42 00 02 03 %02x %02x %02x %02x 00 f7",
		led_id, r, g, b
	))
end

local function make_popup_icon_event(line1, colortype1, color1, line2, colortype2, color2, icon)
	return make_screen_event(0x1b, line1, line2, icon, colortype1, color1, colortype2, color2)
end

local function make_fader_popup_event(line1, line2, hw_value, colortype, color)
	line1 = line1 or ""
	line2 = line2 or ""
	colortype = colortype or 1
	color = color or COLOR.WHITE
	hw_value = hw_value or 0

	local a1 = string_to_hex_bytes(line2)
	local a2 = string_to_hex_bytes(line1)

	local msg =
		"f0 00 20 6b 7f 42 " ..
		"00 02 04 " ..
		"1d " ..
		"00 " .. a1 .. " 00 " ..
		"01 " .. a2 .. " 00 " ..
		"02 " .. string.format("%02x", hw_value) .. " 00 " ..
		"03 " .. string.format("%02x", colortype) .. " 00 " ..
		"04 " .. string.format("%02x %02x %02x", color[1], color[2], color[3]) .. " 00 " ..
		"f7"

	return remote.make_midi(msg)
end

local function make_knob_popup_event(line1, line2, hw_value, colortype, color)
	line1 = line1 or ""
	line2 = line2 or ""
	colortype = colortype or 1
	color = color or COLOR.WHITE
	hw_value = hw_value or 0

	local a1 = string_to_hex_bytes(line2)
	local a2 = string_to_hex_bytes(line1)

	local msg =
		"f0 00 20 6b 7f 42 " ..
		"00 02 04 " ..
		"1c " ..
		"00 " .. a1 .. " 00 " ..
		"01 " .. a2 .. " 00 " ..
		"02 " .. string.format("%02x", hw_value) .. " 00 " ..
		"03 " .. string.format("%02x", colortype) .. " 00 " ..
		"04 " .. string.format("%02x %02x %02x", color[1], color[2], color[3]) .. " 00 " ..
		"f7"

	return remote.make_midi(msg)
end

local function make_ctx_button_event(button_id, button_type, line_number, color_type, icon, color, line1, line2)
	local msg =
		"f0 00 20 6b 7f 42 00 02 04 " ..
		string.format("%02x ", button_id)

	if button_type ~= nil then
		msg = msg .. string.format("00 %02x 00 ", button_type)
	end

	if line_number ~= nil then
		msg = msg .. string.format("01 %02x 00 ", line_number)
	end

	if color_type ~= nil then
		msg = msg .. string.format("02 %02x 00 ", color_type)
	end

	if icon ~= nil then
		msg = msg .. string.format("03 %02x 00 ", icon)
	end

	if color ~= nil then
		msg = msg .. string.format("04 %02x %02x %02x 00 ", color[1], color[2], color[3])
	end

	if line1 ~= nil then
		msg = msg .. "05 " .. string_to_hex_bytes(line1) .. " 00 "
	end

	if line2 ~= nil then
		msg = msg .. "06 " .. string_to_hex_bytes(line2) .. " 00 "
	end

	msg = msg .. "f7"
	return remote.make_midi(msg)
end

local function make_ctx_button_clear_event(button_id)
	return remote.make_midi(string.format(
		"f0 00 20 6b 7f 42 00 02 04 %02x 00 00 00 f7",
		button_id
	))
end