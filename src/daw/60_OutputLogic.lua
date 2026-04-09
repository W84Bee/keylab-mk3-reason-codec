local function append_led_updates(ret)
	for _, key in ipairs(LED_ORDER) do
		if STATE.state[key] ~= STATE.sent[key] then
			local cfg = LED_MAP[key]
			local color = (STATE.state[key] > 0) and cfg.on or cfg.off
			ret[#ret + 1] = make_led_event(cfg.led, color[1], color[2], color[3])
			STATE.sent[key] = STATE.state[key]
		end
	end
end

local function append_local_momentary_led_updates(ret)
	for _, key in ipairs(LOCAL_MOMENTARY_LED_ORDER) do
		local cfg = LOCAL_MOMENTARY_LED_MAP[key]
		if STATE.local_led_state[key] ~= STATE.local_led_sent[key] then
			local color = (STATE.local_led_state[key] > 0) and cfg.on or cfg.off
			ret[#ret + 1] = make_led_event(cfg.led, color[1], color[2], color[3])
			STATE.local_led_sent[key] = STATE.local_led_state[key]
		end
	end
end

local function append_blank_ctx_button(ret, button_id)
	ret[#ret + 1] = make_ctx_button_event(
		button_id,
		nil,
		0x01,
		0x01,
		nil,
		nil,
		"",
		""
	)
end

local function append_text_ctx_button(ret, button_id, label, style, color)
	ret[#ret + 1] = make_ctx_button_event(
		button_id,
		style or CTX_STYLE.TEXT_BLACK_BG,
		0x01,
		0x01,
		nil,
		color or COLOR.WHITE,
		label,
		nil
	)
end

local function append_icon_ctx_button(ret, button_id, icon, is_on, on_color, off_color)
	ret[#ret + 1] = make_ctx_button_event(
		button_id,
		ctx_icon_toggle_style(is_on),
		0x01,
		0x01,
		icon,
		is_on and on_color or off_color,
		nil,
		nil
	)
end

local function get_any_track_solo()
	return (STATE.state["any_track_solo"] or 0) > 0
end

local function get_master_focus_toggle_state()
	local actual_mute_on = (STATE.state["mixer_mute_" .. tostring(STATE.focused_strip)] or 0) > 0
	local actual_solo_on = (STATE.state["mixer_solo_" .. tostring(STATE.focused_strip)] or 0) > 0
	return actual_mute_on or (get_any_track_solo() and not actual_solo_on), actual_solo_on
end

local function get_proxy_toggle_state()
	local actual_mute_on = (STATE.state["screen_button_5"] or 0) > 0
	local actual_solo_on = (STATE.state["screen_button_6"] or 0) > 0
	return actual_mute_on or (get_any_track_solo() and not actual_solo_on), actual_solo_on
end

local function render_main_screen()
	local spec = get_context_screen_spec(STATE.context_mode)
	return make_screen_icon_event(
		spec.line1(),
		spec.line2(),
		spec.icon(),
		1, COLOR.WHITE,
		1, COLOR.WHITE
	)
end

local function append_all_blank_ctx_buttons(ret)
	append_blank_ctx_button(ret, CTX_BUTTON.TOP_1)
	append_blank_ctx_button(ret, CTX_BUTTON.TOP_2)
	append_blank_ctx_button(ret, CTX_BUTTON.TOP_3)
	append_blank_ctx_button(ret, CTX_BUTTON.TOP_4)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_1)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_2)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_3)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_4)
end

local function append_master_soft_buttons(ret)
	local mute_on, solo_on = get_master_focus_toggle_state()

	append_text_ctx_button(ret, CTX_BUTTON.TOP_1, string.format("Ch %d - %d", get_bank_first_channel(), get_bank_last_channel()), CTX_STYLE.TEXT_TINT_BG, COLOR.WHITE)
	append_blank_ctx_button(ret, CTX_BUTTON.TOP_2)
	append_text_ctx_button(ret, CTX_BUTTON.TOP_3, "Bank -")
	append_text_ctx_button(ret, CTX_BUTTON.TOP_4, "Bank +")
	append_icon_ctx_button(ret, CTX_BUTTON.BOTTOM_1, SMALL_ICON.MUTE, mute_on, COLOR.RED, COLOR.RED_DIM)
	append_icon_ctx_button(ret, CTX_BUTTON.BOTTOM_2, SMALL_ICON.SOLO, solo_on, COLOR.GREEN, COLOR.GREEN_DIM)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_3)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_4)
end

local function append_proxy_bottom_toggle_buttons(ret)
	local mute_on, solo_on = get_proxy_toggle_state()
	append_icon_ctx_button(ret, CTX_BUTTON.BOTTOM_1, SMALL_ICON.MUTE, mute_on, COLOR.RED, COLOR.RED_DIM)
	append_icon_ctx_button(ret, CTX_BUTTON.BOTTOM_2, SMALL_ICON.SOLO, solo_on, COLOR.GREEN, COLOR.GREEN_DIM)
end

local function append_mixer_soft_buttons(ret)
	append_text_ctx_button(ret, CTX_BUTTON.TOP_1, get_mixer_page_label(STATE.mixer_page), CTX_STYLE.TEXT_TINT_BG, COLOR.WHITE)
	append_blank_ctx_button(ret, CTX_BUTTON.TOP_2)
	append_text_ctx_button(ret, CTX_BUTTON.TOP_3, "Page -")
	append_text_ctx_button(ret, CTX_BUTTON.TOP_4, "Page +")
	append_proxy_bottom_toggle_buttons(ret)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_3)
	append_blank_ctx_button(ret, CTX_BUTTON.BOTTOM_4)
end

local function append_device_soft_buttons(ret)
	local page_label = get_device_page_label(STATE.selected_device, STATE.device_page)
	local page_indicator = get_device_page_indicator()

	append_text_ctx_button(ret, CTX_BUTTON.TOP_1, page_label, CTX_STYLE.TEXT_TINT_BG, COLOR.WHITE)

	if page_indicator ~= "" then
		append_text_ctx_button(ret, CTX_BUTTON.TOP_2, page_indicator, CTX_STYLE.TEXT_TINT_BG, COLOR.BLACK)
	else
		append_blank_ctx_button(ret, CTX_BUTTON.TOP_2)
	end

	append_text_ctx_button(ret, CTX_BUTTON.TOP_3, "Page -")
	append_text_ctx_button(ret, CTX_BUTTON.TOP_4, "Page +")
	append_proxy_bottom_toggle_buttons(ret)
	append_text_ctx_button(ret, CTX_BUTTON.BOTTOM_3, "Patch -")
	append_text_ctx_button(ret, CTX_BUTTON.BOTTOM_4, "Patch +")
end

local SOFT_BUTTON_RENDERERS = {
	transport = append_all_blank_ctx_buttons,
	master = append_master_soft_buttons,
	mixer = append_mixer_soft_buttons,
	device = append_device_soft_buttons,
}

local function append_active_page_soft_buttons(ret)
	ret[#ret + 1] = make_ctx_button_clear_event(CTX_BUTTON.CLEAR_ALL)
	local render = SOFT_BUTTON_RENDERERS[STATE.context_mode] or SOFT_BUTTON_RENDERERS.device
	render(ret)
end

local function render_popup_screen()
	if STATE.popup_mode == "fader" then
		return make_fader_popup_event(
			STATE.popup_line1,
			STATE.popup_line2,
			STATE.popup_hw_value,
			1,
			COLOR.WHITE
		)
	elseif STATE.popup_mode == "knob" then
		return make_knob_popup_event(
			STATE.popup_line1,
			STATE.popup_line2,
			STATE.popup_hw_value,
			1,
			COLOR.WHITE
		)
	end

	return make_popup_icon_event(
		STATE.popup_line1,
		1, COLOR.WHITE,
		STATE.popup_line2,
		1, COLOR.WHITE,
		POPUP_ICON
	)
end
