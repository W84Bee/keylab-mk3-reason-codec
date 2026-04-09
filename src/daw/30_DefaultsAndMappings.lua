local function seed_numbered_keys(dst, prefix, first_index, last_index, value)
	for i = first_index, last_index do
		dst[prefix .. tostring(i)] = value
	end
end

local function build_default_state()
	local state = {
		stop = 0,
		play = 0,
		record = 0,
		loop = 0,
		rew = 0,
		ffwd = 0,
		metro = 0,
		quantize = 0,

		screen_button_5 = 0,
		screen_button_6 = 0,
		screen_button_7 = 0,
		any_track_solo = 0,

		selected_track_name = "",
		target_mode = "",
		device_name = "",
		device_icon = "",

		mix_level = 0,
		mix_pan = 0,
		mix_width = 0,

		eq_lpf_freq = 0,
		eq_hpf_freq = 0,
		eq_hf_gain = 0,
		eq_hf_freq = 0,
		eq_hmf_gain = 0,
		eq_hmf_freq = 0,
		eq_hmf_q = 0,
		eq_lmf_gain = 0,
		eq_lmf_freq = 0,
		eq_lmf_q = 0,

		dyn_c_ratio = 0,
		dyn_c_threshold = 0,
		dyn_c_release = 0,
		dyn_g_range = 0,
		dyn_g_threshold = 0,
		dyn_g_release = 0,
		dyn_g_hold = 0,

		input_gain = 0,
		encoder_9 = 120,
	}

	seed_numbered_keys(state, "channel_name_", 1, 8, "")
	seed_numbered_keys(state, "fader_", 1, 9, 0)
	seed_numbered_keys(state, "encoder_", 1, 8, 0)
	seed_numbered_keys(state, "mixer_mute_", 1, 8, 0)
	seed_numbered_keys(state, "mixer_solo_", 1, 8, 0)
	seed_numbered_keys(state, "send_level_", 1, 8, 0)
	seed_numbered_keys(state, "send_on_", 1, 8, 0)
	seed_numbered_keys(state, "device_encoder_", 1, 8, 0)

	return state
end

local function build_default_sent_state()
	local state = {
		stop = -1,
		play = -1,
		record = -1,
		loop = -1,
		rew = -1,
		ffwd = -1,
		metro = -1,
		quantize = -1,

		screen_button_5 = -1,
		screen_button_6 = -1,
		screen_button_7 = -1,
		any_track_solo = -1,

		selected_track_name = "",
		target_mode = "",
		device_name = "",
		device_icon = "",

		mix_level = -1,
		mix_pan = -999,
		mix_width = -999,

		eq_lpf_freq = -999,
		eq_hpf_freq = -999,
		eq_hf_gain = -999,
		eq_hf_freq = -999,
		eq_hmf_gain = -999,
		eq_hmf_freq = -999,
		eq_hmf_q = -999,
		eq_lmf_gain = -999,
		eq_lmf_freq = -1,
		eq_lmf_q = -1,

		dyn_c_ratio = -999,
		dyn_c_threshold = -999,
		dyn_c_release = -999,
		dyn_g_range = -999,
		dyn_g_threshold = -999,
		dyn_g_release = -999,
		dyn_g_hold = -999,

		input_gain = -999,
		encoder_9 = -999,
	}

	seed_numbered_keys(state, "channel_name_", 1, 8, "")
	seed_numbered_keys(state, "fader_", 1, 9, -1)
	seed_numbered_keys(state, "encoder_", 1, 8, -999)
	seed_numbered_keys(state, "mixer_mute_", 1, 8, -1)
	seed_numbered_keys(state, "mixer_solo_", 1, 8, -1)
	seed_numbered_keys(state, "send_level_", 1, 8, -1)
	seed_numbered_keys(state, "send_on_", 1, 8, -1)
	seed_numbered_keys(state, "device_encoder_", 1, 8, -1)

	return state
end

local DEFAULT_STATE = build_default_state()
local DEFAULT_SENT_STATE = build_default_sent_state()

local LED_MAP = {
	stop = { led = LED.STOP, on = COLOR.WHITE, off = COLOR.WHITE_DIM },
	play = { led = LED.PLAY, on = COLOR.GREEN, off = COLOR.GREEN_DIM },
	record = { led = LED.RECORD, on = COLOR.RED, off = COLOR.RED_DIM },
	loop = { led = LED.LOOP, on = COLOR.WHITE, off = COLOR.WHITE_DIM },
	rew = { led = LED.REW, on = COLOR.WHITE, off = COLOR.WHITE_DIM },
	ffwd = { led = LED.FFWD, on = COLOR.WHITE, off = COLOR.WHITE_DIM },
	metro = { led = LED.METRONOME, on = COLOR.WHITE, off = COLOR.WHITE_DIM },
	quantize = { led = LED.QUANTIZE, on = COLOR.WHITE, off = COLOR.WHITE_DIM }
}

local LOCAL_MOMENTARY_LED_CONFIG = {
	tap = { led = LED.TAP, on = COLOR.WHITE, off = COLOR.AMBER_DIM },
	undo = { led = LED.UNDO, on = COLOR.WHITE, off = COLOR.WHITE_DIM },
	redo = { led = LED.REDO, on = COLOR.WHITE, off = COLOR.WHITE_DIM }
}

local LOCAL_MOMENTARY_LED_MAP = {}

local LED_ORDER = {
	"stop",
	"play",
	"record",
	"loop",
	"rew",
	"ffwd",
	"metro",
	"quantize"
}

local LOCAL_MOMENTARY_LED_ORDER = {
	"tap",
	"undo",
	"redo"
}