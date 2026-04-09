local emit_virtual_control
local sync_selected_channel_from_focus

-- Resets the local momentary LED cache used for buttons whose LED state is
-- maintained by the codec rather than mirrored from host track_state items.
local function init_local_led_state()
	STATE.local_led_state = {}
	STATE.local_led_sent = {}

	for _, key in ipairs(LOCAL_MOMENTARY_LED_ORDER) do
		STATE.local_led_state[key] = 0
		STATE.local_led_sent[key] = -1
	end
end

-- Shallow-copy a flat table. Used for duplicating default runtime state tables
-- into live mutable state during codec initialization.
local function copy_table(src)
	local dst = {}
	for k, v in pairs(src) do
		dst[k] = v
	end
	return dst
end

-- Returns the current Remote clock in milliseconds when available.
local function now_ms()
	if remote.get_time_ms ~= nil then
		return remote.get_time_ms()
	end

	return os.time() * 1000
end

local function string_to_hex_bytes(str)
	local bytes = {}
	for i = 1, #str do
		bytes[#bytes + 1] = string.format("%02x", string.byte(str, i))
	end
	return table.concat(bytes, " ")
end


-- Constrains a numeric value to the supplied inclusive range.
local function clamp(value, min_value, max_value)
	if value < min_value then return min_value end
	if value > max_value then return max_value end
	return value
end

local function pan_to_hw_value(pan)
	pan = clamp(pan or 0, -100, 100)
	return clamp(math.floor(((pan + 100) / 200) * 127 + 0.5), 0, 127)
end

-- Builds fast lookup maps between Remote item indices and codec state keys.
-- Only items flagged with track_state are mirrored back into STATE.state.
local function build_index_maps()
	STATE.idx = {}
	VALUE_INDEX_TO_KEY = {}
	TEXT_INDEX_TO_KEY = {}

	for i, item in ipairs(ITEMS) do
		STATE.idx[item.name] = i

		if item.track_state then
			if item.output == "text" then
				TEXT_INDEX_TO_KEY[i] = item.name
			else
				VALUE_INDEX_TO_KEY[i] = item.name
			end
		end
	end
end

local function extract_cc_from_pattern(pattern)
	local cc_hex = string.match(pattern, "^b0%s+([0-9a-fA-F][0-9a-fA-F])%s")
	if cc_hex ~= nil then
		return tonumber(cc_hex, 16)
	end
	return nil
end

-- Builds a CC-to-LED description table for controls whose LED feedback is
-- handled locally instead of coming from host state changes.
local function build_local_momentary_led_map()
	LOCAL_MOMENTARY_LED_MAP = {}

	for _, input in ipairs(INPUTS) do
		local cfg = LOCAL_MOMENTARY_LED_CONFIG[input.name]
		if cfg ~= nil then
			local cc = extract_cc_from_pattern(input.pattern)
			assert(cc ~= nil, "Could not extract CC from pattern for local LED item: " .. input.name)

			LOCAL_MOMENTARY_LED_MAP[input.name] = {
				cc = cc,
				led = cfg.led,
				on = cfg.on,
				off = cfg.off
			}
		end
	end

	for _, key in ipairs(LOCAL_MOMENTARY_LED_ORDER) do
		assert(
			LOCAL_MOMENTARY_LED_MAP[key] ~= nil,
			"Missing local momentary LED mapping for item: " .. key
		)
	end
end

local function format_level_value(value)
	value = value or 0
	return string.format("Level: %d", value)
end

local function format_pan_value(value)
	value = clamp(math.floor((value or 0) + 0.5), -100, 100)

	if value == 0 then
		return "Center"
	elseif value < 0 then
		return string.format("L: %d", math.abs(value))
	else
		return string.format("R: %d", value)
	end
end

local function mark_screen_dirty()
	STATE.screen_dirty = true
end

local function mark_soft_buttons_dirty()
	STATE.soft_buttons_dirty = true
end

local function get_bank_first_channel()
	return STATE.bank_offset + 1
end

local function get_bank_last_channel()
	return STATE.bank_offset + 8
end

local function set_focused_strip(strip_index)
	if strip_index >= 1 and strip_index <= 8 then
		STATE.focused_strip = strip_index
	end
end

local function focus_strip(strip, event)
	set_focused_strip(strip)
	sync_selected_channel_from_focus()

	if event ~= nil then
		emit_virtual_control("focused_channel", STATE.selected_channel, event)
	end

	mark_screen_dirty()
	mark_soft_buttons_dirty()
end

local function bank_down()
	if STATE.bank_offset >= 8 then
		STATE.bank_offset = STATE.bank_offset - 8
		STATE.bank_hint_until = now_ms() + 1500
		mark_screen_dirty()
	end
end

local function bank_up()
	local next_offset = STATE.bank_offset + 8
	if next_offset > (MAX_FOCUS_CHANNEL - 8) then
		next_offset = MAX_FOCUS_CHANNEL - 8
	end
	if next_offset < 0 then
		next_offset = 0
	end

	if next_offset ~= STATE.bank_offset then
		STATE.bank_offset = next_offset
		STATE.bank_hint_until = now_ms() + 1500
		if STATE.focused_strip > 8 then
			STATE.focused_strip = 8
		end

		sync_selected_channel_from_focus()
		mark_screen_dirty()
		mark_soft_buttons_dirty()
	end
end

local function get_focused_channel_number()
	return STATE.bank_offset + STATE.focused_strip
end

local function get_channel_name_for_strip(strip_index)
	local key = "channel_name_" .. tostring(strip_index)
	local name = STATE.state[key] or ""

	if name ~= "" then
		return name
	end

	return string.format("Channel %d", STATE.bank_offset + strip_index)
end

get_focused_channel_name = function()
	local key = "channel_name_" .. tostring(STATE.focused_strip)
	local name = STATE.state[key] or ""
	if name ~= "" then
		return name
	end
	return string.format("Channel %d", get_focused_channel_number())
end

local function popup_active()
	return STATE.popup_visible
end

-- Shared popup initializer used by all popup presentation modes.
local function show_popup(mode, line1, line2, hw_value, icon, duration_ms)
	STATE.popup_mode = mode
	STATE.popup_line1 = line1 or ""
	STATE.popup_line2 = line2 or ""
	POPUP_ICON = icon or ICON.FADERS
	STATE.popup_hw_value = clamp(hw_value or 0, 0, 127)
	STATE.last_popup_input_ms = now_ms()
	STATE.popup_visible = true
	mark_screen_dirty()
end

local function show_text_popup(line1, line2, icon, duration_ms)
	show_popup("text", line1, line2, 0, icon, duration_ms)
end

local function show_fader_graphic_popup(line1, line2, hw_value, duration_ms)
	show_popup("fader", line1, line2, hw_value, ICON.FADERS, duration_ms)
end

local function show_knob_graphic_popup(line1, line2, hw_value, duration_ms)
	show_popup("knob", line1, line2, hw_value, ICON.FADERS, duration_ms)
end

local function get_channel_name_for_fader(strip_index)
	if strip_index == 9 then
		return "Master Volume"
	end
	return get_channel_name_for_strip(strip_index)
end

local function show_fader_popup(strip_index, raw_value)
	local line1
	local line2

	if STATE.context_mode == "master" then
		line1 = get_channel_name_for_fader(strip_index)
		line2 = format_level_value(raw_value)
	else
		line1 = STATE.selected_track_name ~= "" and STATE.selected_track_name or "Track"
		line2 = format_level_value(raw_value)
	end

	show_fader_graphic_popup(line1, line2, raw_value or 0)
end

local function format_percent_0_100(value)
	value = clamp(value or 0, 0, 127)
	return string.format("%d%%", math.floor((value / 127) * 100 + 0.5))
end

local function get_send_label(strip_index)
	return string.format("Send FX %d", strip_index)
end

local function show_send_popup(strip_index, level_value)
	show_knob_graphic_popup(
		get_send_label(strip_index),
		format_percent_0_100(level_value),
		clamp(level_value or 0, 0, 127)
	)
end

local function show_send_encoder_popup(strip_index)
	local current_value = STATE.state["send_level_" .. tostring(strip_index)] or 0
	show_send_popup(strip_index, current_value)
end

local function show_pan_encoder_popup(strip_index)
	local line1 = get_channel_name_for_strip(strip_index)
	local pan_value = STATE.state["encoder_" .. tostring(strip_index)] or 0
	local line2 = format_pan_value(pan_value)
	local hw_value = pan_to_hw_value(pan_value)

	show_knob_graphic_popup(line1, line2, hw_value)
end


local function format_tempo_value(value)
	value = value or 120
	return string.format("%d BPM", math.floor(value + 0.5))
end

local function show_encoder_popup(strip_index)
	if strip_index == 9 then
		local tempo_value = STATE.state["encoder_9"] or 120
		local hw_value = clamp(math.floor((tempo_value / 999) * 127 + 0.5), 0, 127)

		show_knob_graphic_popup("Tempo", format_tempo_value(tempo_value), hw_value)
		return
	end

	if STATE.context_mode == "mixer" and STATE.mixer_page == "sends" then
		show_send_encoder_popup(strip_index)
		return
	end

	show_pan_encoder_popup(strip_index)
end

local function get_focused_channel_absolute()
	return STATE.bank_offset + STATE.focused_strip
end

sync_selected_channel_from_focus = function()
	STATE.selected_channel = get_focused_channel_absolute()
end

local function ctx_icon_toggle_style(is_on)
	return is_on and CTX_STYLE.ICON_ACTIVE or CTX_STYLE.ICON_BLACK_BG
end

local function emit_item_input(item_name, value, event)
	remote.handle_input({
		item = STATE.idx[item_name],
		value = value,
		time_stamp = event.time_stamp
	})
end

local function emit_button_press(item_name, event, pressed)
	emit_item_input(item_name, pressed and 1 or 0, event)
end

-- Emits a virtual Remote input event for a codec-defined item.
emit_virtual_control = function(item_name, value, event)
	remote.handle_input({
		item = STATE.idx[item_name],
		value = value,
		time_stamp = event.time_stamp
	})
end

local MIXER_PAGE_SELECTOR_ITEM = {
	fader = "select_mixer_page_fader",
	sends = "select_mixer_page_sends",
	eq = "select_mixer_page_eq",
	dynamics = "select_mixer_page_dynamics",
	input = "select_mixer_page_input",
}

local function sync_reason_document_target_group(event)
	if event == nil then
		return
	end

	if STATE.context_mode == "device" then
		emit_button_press("select_target_device", event, true)
	elseif STATE.context_mode == "mixer" or STATE.context_mode == "master" then
		emit_button_press("select_target_mixer", event, true)
	end
end

local function sync_mixer_page_group(event)
	if event == nil or STATE.context_mode ~= "mixer" then
		return
	end

	local item_name = MIXER_PAGE_SELECTOR_ITEM[STATE.mixer_page]
	if item_name ~= nil then
		emit_button_press(item_name, event, true)
	end
end

local DEVICE_PAGES_PER_BANK = 7
local DEVICE_PAGE_BANK_COUNT = 3

local function get_device_page_bank_slot(page)
    local zero_based = (page or 1) - 1
    local bank = math.floor(zero_based / DEVICE_PAGES_PER_BANK) + 1
    local slot = (zero_based % DEVICE_PAGES_PER_BANK) + 1
    return bank, slot
end

local function get_device_page_bank_capacity()
    return DEVICE_PAGES_PER_BANK * DEVICE_PAGE_BANK_COUNT
end

local function sync_device_page_group(event)
    if event == nil or STATE.context_mode ~= "device" then
        return
    end

    local bank, slot = get_device_page_bank_slot(STATE.device_page)

    for bank_index = 1, DEVICE_PAGE_BANK_COUNT do
        local bank_cfg = DEVICE_PAGE_SELECTOR_BANKS[bank_index]
        if bank_cfg ~= nil then
            if bank_index == bank then
                local item_name = bank_cfg.slots[slot]
                if item_name ~= nil then
                    emit_button_press(item_name, event, true)
                end
            else
                emit_button_press(bank_cfg.inactive, event, true)
            end
        end
    end
end

-- Synchronizes the codec UI context from the host-reported target_mode string.
-- Unknown modes intentionally fall back to device context.
local function sync_context_from_target_mode(event)
	local old_context = STATE.context_mode
	local old_mixer_page = STATE.mixer_page

	local mode = string.lower((STATE.target_mode or ""):gsub("^%s+", ""):gsub("%s+$", ""))

	if mode == "transport" then
		STATE.context_mode = "transport"
	elseif mode == "master" then
		STATE.context_mode = "master"
		STATE.mixer_page = "fader"
	elseif mode == "mixer" then
		STATE.context_mode = "mixer"
	else
		STATE.context_mode = "device"
	end

	if STATE.context_mode ~= old_context or STATE.mixer_page ~= old_mixer_page then
		mark_screen_dirty()
		mark_soft_buttons_dirty()
	end

	sync_reason_document_target_group(event)

	if STATE.context_mode == "mixer" then
		sync_mixer_page_group(event)
	elseif STATE.context_mode == "device" then
		sync_device_page_group(event)
	end
end

local function get_ordered_value(order, current, step)
	local idx = 1

	for i, value in ipairs(order) do
		if value == current then
			idx = i
			break
		end
	end

	idx = idx + step
	if idx < 1 then
		idx = #order
	elseif idx > #order then
		idx = 1
	end

	return order[idx]
end

local function set_mixer_page(page, event)
	STATE.mixer_page = page
	mark_screen_dirty()
	mark_soft_buttons_dirty()
	sync_mixer_page_group(event)
end

local function prev_mixer_page(event)
	set_mixer_page(get_ordered_value(MIXER_PAGE_ORDER, STATE.mixer_page or MIXER_PAGE_ORDER[1], -1), event)
end

local function next_mixer_page(event)
	set_mixer_page(get_ordered_value(MIXER_PAGE_ORDER, STATE.mixer_page or MIXER_PAGE_ORDER[1], 1), event)
end

local function set_device_page(page, event)
	STATE.device_page = page
	mark_screen_dirty()
	mark_soft_buttons_dirty()
	sync_device_page_group(event)
end

local function prev_device_page(event)
	local order = get_device_page_order(STATE.selected_device)
	set_device_page(get_ordered_value(order, STATE.device_page or order[1], -1), event)
end

local function next_device_page(event)
	local order = get_device_page_order(STATE.selected_device)
	set_device_page(get_ordered_value(order, STATE.device_page or order[1], 1), event)
end

local function get_device_page_indicator()
    local order = get_device_page_order(STATE.selected_device)
    local total = #order

    if total <= 1 then
        return ""
    end

    local current = STATE.device_page or 1
    if current < 1 then current = 1 end
    if current > total then current = total end

    return tostring(current) .. "/" .. tostring(total)
end

-- Resolves which virtual Remote item a physical fader should drive for the
-- current context and page.
local function get_fader_input_route(strip_index)
	if strip_index < 1 or strip_index > 9 then
		return nil
	end

	if strip_index == 9 then
		if STATE.context_mode == "master" then
			return "route_master_level"
		elseif STATE.context_mode == "device" then
			return "fader_9"
		else
			return nil
		end
	end

	if STATE.context_mode == "master" then
		return "route_master_level"
	elseif STATE.context_mode == "mixer" then
		if STATE.mixer_page == "fader" and strip_index == 1 then
			return "mix_level"
		elseif STATE.mixer_page == "eq" and strip_index == 1 then
			return "eq_lmf_freq"
		elseif STATE.mixer_page == "eq" and strip_index == 2 then
			return "eq_lmf_q"
		end
	elseif STATE.context_mode == "device" then
		return "fader_" .. tostring(strip_index)
	end

	return nil
end

-- Resolves which virtual Remote item a physical encoder should drive for the
-- current context and page.
local function get_encoder_input_route(strip_index)
	if strip_index == 9 then
		return "tempo"
	end

	if STATE.context_mode == "master" then
		return "route_master_pan"
	elseif STATE.context_mode == "mixer" then
		if STATE.mixer_page == "sends" then
			return "send_level_" .. tostring(strip_index)
		elseif STATE.mixer_page == "fader" then
			if strip_index == 1 then return "mix_pan" end
			if strip_index == 2 then return "mix_width" end
		elseif STATE.mixer_page == "eq" then
			local map = {
				[1]="eq_lpf_freq",[2]="eq_hpf_freq",[3]="eq_hf_gain",[4]="eq_hf_freq",
				[5]="eq_hmf_gain",[6]="eq_hmf_freq",[7]="eq_hmf_q",[8]="eq_lmf_gain"
			}
			return map[strip_index]
		elseif STATE.mixer_page == "dynamics" then
			local map = {
				[1]="dyn_c_ratio",[2]="dyn_c_threshold",[3]="dyn_c_release",[4]="dyn_g_range",
				[5]="dyn_g_threshold",[6]="dyn_g_release",[7]="dyn_g_hold"
			}
			return map[strip_index]
		elseif STATE.mixer_page == "input" then
			if strip_index == 1 then return "input_gain" end
		end
	elseif STATE.context_mode == "device" then
		if strip_index <= 8 then
			return "device_encoder_" .. tostring(strip_index)
		end
	end

	return nil
end

local function get_item_feedback_text(item_name)
	local idx = STATE.idx[item_name]
	if idx == nil then
		return nil, nil
	end

	local st = remote.get_item_state(idx)

	local line1 = nil
	local line2 = nil

	if st ~= nil then
		if st.remote_item_name ~= nil and st.remote_item_name ~= "" then
			line1 = st.remote_item_name
		end

		if st.text_value ~= nil and st.text_value ~= "" then
			line2 = st.text_value
		end

		if (line1 == nil or line1 == "") and st.name_and_value ~= nil and st.name_and_value ~= "" then
			local colon_pos = string.find(st.name_and_value, ":")
			if colon_pos ~= nil then
				line1 = string.sub(st.name_and_value, 1, colon_pos - 1)
				line2 = string.sub(st.name_and_value, colon_pos + 2)
			end
		end
	end

	if line1 == nil or line1 == "" then
		local n = remote.get_item_name(idx)
		if n ~= nil and n ~= "" then
			line1 = n
		end
	end

	if (line1 == nil or line1 == "") or (line2 == nil or line2 == "") then
		local nv = remote.get_item_name_and_value(idx)
		if nv ~= nil and nv ~= "" then
			local colon_pos = string.find(nv, ":")
			if colon_pos ~= nil then
				if line1 == nil or line1 == "" then
					line1 = string.sub(nv, 1, colon_pos - 1)
				end
				if line2 == nil or line2 == "" then
					line2 = string.sub(nv, colon_pos + 2)
				end
			elseif line2 == nil or line2 == "" then
				line2 = nv
			end
		end
	end

	return line1, line2
end

local function show_tempo_popup_from_value(tempo_value)
	local hw_value = clamp(math.floor((tempo_value / 999) * 127 + 0.5), 0, 127)
	show_knob_graphic_popup("Tempo", format_tempo_value(tempo_value), hw_value)
end

local function show_pan_popup(strip_index, pan_value)
	show_knob_graphic_popup(
		get_channel_name_for_strip(strip_index),
		format_pan_value(pan_value),
		pan_to_hw_value(pan_value)
	)
end

local function show_encoder_delta_popup(strip_index, delta)
	local route = get_encoder_input_route(strip_index)

	if route == "tempo" then
		local current_value = STATE.state["encoder_9"] or 120
		local predicted_value = clamp(current_value + delta, 1, 999)
		show_tempo_popup_from_value(predicted_value)
		return predicted_value

	elseif route == "route_master_pan" then
		local current_value = STATE.state["encoder_" .. tostring(strip_index)] or 0
		local predicted_value = clamp(current_value + delta, -100, 100)
		show_pan_popup(strip_index, predicted_value)
		return predicted_value

	elseif string.match(route or "", "^send_level_%d+$") then
		local current_value = STATE.state[route] or 0
		local predicted_value = clamp(current_value + delta, 0, 127)
		show_send_popup(strip_index, predicted_value)
		return predicted_value

	elseif route == "mix_pan" then
		local current_value = STATE.state["mix_pan"] or 0
		local predicted_value = clamp(current_value + delta, -100, 100)
		show_knob_graphic_popup("Pan", format_pan_value(predicted_value), pan_to_hw_value(predicted_value))
		return predicted_value

	elseif route == "mix_width" then
		local current_value = STATE.state["mix_width"] or 0
		local predicted_value = clamp(current_value + delta, 0, 127)
		show_knob_graphic_popup("Stereo Width", format_percent_0_100(predicted_value), predicted_value)
		return predicted_value
	end	
	return nil
end

local function get_device_page_bank_info(page)
    local zero_based = page - 1
    local bank = math.floor(zero_based / 7) + 1
    local slot = (zero_based % 7) + 1
    return bank, slot
end

local function show_device_mapped_popup(item_name, hw_value, is_fader)
	local line1, line2 = get_item_feedback_text(item_name)

	if line1 == nil or line1 == "" then
		return
		-- line1 = item_name
	end
	if line2 == nil or line2 == "" then
		line2 = ""
	end

	local v = clamp(hw_value or 0, 0, 127)

	if is_fader then
		show_fader_graphic_popup(line1, line2, v)
	else
		show_knob_graphic_popup(line1, line2, v)
	end
end

local function is_encoder_touch_cc(cc)
	return (cc >= 0x08 and cc <= 0x10) or cc == 0x26
end

local function is_fader_touch_cc(cc)
	return (cc >= 0x1C and cc <= 0x1F) or (cc >= 0x21 and cc <= 0x25)
end

local function handle_soft_button(button_id, event, pressed)
	if STATE.context_mode == "transport" then
		return
	end

	if STATE.context_mode == "master" then
		if button_id == CTX_BUTTON.TOP_3 then
			if pressed then
				bank_down()
				emit_button_press("prev_bank_8", event, true)
			end
		elseif button_id == CTX_BUTTON.TOP_4 then
			if pressed then
				bank_up()
				emit_button_press("next_bank_8", event, true)
			end
		elseif button_id == CTX_BUTTON.BOTTOM_1 then
			emit_button_press("mixer_mute_" .. tostring(STATE.focused_strip), event, pressed)
		elseif button_id == CTX_BUTTON.BOTTOM_2 then
			emit_button_press("mixer_solo_" .. tostring(STATE.focused_strip), event, pressed)
		end
		return
	end

	if STATE.context_mode == "device" then
		if button_id == CTX_BUTTON.TOP_3 then
			if pressed then
				prev_device_page(event)
			end
		elseif button_id == CTX_BUTTON.TOP_4 then
			if pressed then
				next_device_page(event)
			end
		elseif button_id == CTX_BUTTON.BOTTOM_1 then
			if pressed then
				emit_button_press("select_target_device", event, true)
				STATE.deferred_soft_action = "screen_button_5"
				STATE.deferred_soft_context = "device"
			end
		elseif button_id == CTX_BUTTON.BOTTOM_2 then
			if pressed then
				emit_button_press("select_target_device", event, true)
				STATE.deferred_soft_action = "screen_button_6"
				STATE.deferred_soft_context = "device"
			end
		elseif button_id == CTX_BUTTON.BOTTOM_3 then
			if pressed then
				emit_button_press("target_prev_patch", event, true)
			end
		elseif button_id == CTX_BUTTON.BOTTOM_4 then
			if pressed then
				emit_button_press("target_next_patch", event, true)
			end
		end
		return
	end

	if STATE.context_mode == "mixer" then
		if button_id == CTX_BUTTON.TOP_3 then
			if pressed then
				prev_mixer_page(event)
			end
		elseif button_id == CTX_BUTTON.TOP_4 then
			if pressed then
				next_mixer_page(event)
			end
		elseif button_id == CTX_BUTTON.BOTTOM_1 then
			emit_button_press("screen_button_5", event, pressed)
		elseif button_id == CTX_BUTTON.BOTTOM_2 then
			emit_button_press("screen_button_6", event, pressed)
		end
	end
end