-- Runtime-only mutable codec state.
-- Host-mirrored values live in STATE.state / STATE.sent, while UI/session state
-- such as focus, popups, pages, and bank selection lives alongside them here.
STATE = {
    idx = {},
    state = {},
    sent = {},
    local_led_state = {},
    local_led_sent = {},

    bank_offset = 0,
    focused_strip = 1,

    screen_dirty = false,
    soft_buttons_dirty = false,

    popup_visible = false,
    popup_expires_at = 0,
    popup_line1 = "",
    popup_line2 = "",
    popup_mode = "text",
    popup_hw_value = 0,

    selected_channel = 1,
    selected_track_name = "",
    context_mode = "transport", -- transport | master | mixer | device

    selected_device = "",
    device_page = 1,
    mixer_page = "fader", -- fader | sends | eq | dynamics | input

    bank_hint_until = 0,
    target_mode = "",
    deferred_soft_action = nil,
    deferred_soft_context = nil,
    last_popup_input_ms = 0,
    
}