local POPUP_DURATION_MS = 1500
local POPUP_ICON = ICON.FADERS
local BOOT_ICON = ICON.REASON
local BOOT_LINE_1 = "Reason"
local BOOT_LINE_2 = "Connected"
local DISCONNECT_LINE = "Disconnected"

-- Maps physical touch CC numbers to their corresponding strip index.
local TOUCH_CC_TO_STRIP = {
	[0x1C] = 1,
	[0x1D] = 2,
	[0x1E] = 3,
	[0x1F] = 4,
	[0x21] = 5,
	[0x22] = 6,
	[0x23] = 7,
	[0x24] = 8,
	[0x25] = 9,
	[0x08] = 1,
	[0x09] = 2,
	[0x0A] = 3,
	[0x0B] = 4,
	[0x0C] = 5,
	[0x0D] = 6,
	[0x0E] = 7,
	[0x0F] = 8,
	[0x26] = 9
}

-- Maps physical fader CC numbers to strip indices.
local FADER_CC_TO_STRIP = {
	[0x69] = 1,
	[0x6A] = 2,
	[0x6B] = 3,
	[0x6C] = 4,
	[0x6D] = 5,
	[0x6E] = 6,
	[0x6F] = 7,
	[0x70] = 8,
	[0x71] = 9
}

-- Maps physical encoder CC numbers to strip indices.
local ENCODER_CC_TO_STRIP = {
	[0x5B] = 1,
	[0x5C] = 2,
	[0x5E] = 3,
	[0x5F] = 4,
	[0x60] = 5,
	[0x61] = 6,
	[0x66] = 7,
	[0x67] = 8,
	[0x68] = 9
}

local CTX_STYLE = {
	TEXT_BLACK_BG = 0x04,
	TEXT_TINT_BG  = 0x06,
	ICON_BLACK_BG = 0x0A,
	ICON_ACTIVE   = 0x0B
}

local CTX_BUTTON = {
	BOTTOM_1 = 0x01,
	BOTTOM_2 = 0x02,
	BOTTOM_3 = 0x03,
	BOTTOM_4 = 0x04,
	TOP_1 = 0x05,
	TOP_2 = 0x06,
	TOP_3 = 0x07,
	TOP_4 = 0x08,
	CLEAR_ALL = 0x09
}

local SOFT_BUTTON_CC_TO_ID = {
	[0x2D] = CTX_BUTTON.TOP_1,
	[0x2E] = CTX_BUTTON.TOP_2,
	[0x2F] = CTX_BUTTON.TOP_3,
	[0x30] = CTX_BUTTON.TOP_4,
	[0x31] = CTX_BUTTON.BOTTOM_1,
	[0x32] = CTX_BUTTON.BOTTOM_2,
	[0x33] = CTX_BUTTON.BOTTOM_3,
	[0x34] = CTX_BUTTON.BOTTOM_4,
}

local VALUE_INDEX_TO_KEY = {}
local TEXT_INDEX_TO_KEY = {}
local MAX_FOCUS_CHANNEL = 64

local MIXER_PAGE_ORDER = { "fader", "sends", "eq", "dynamics", "input" }
local MIXER_PAGE_LABELS = {
	fader = "Level",
	sends = "Send FX",
	eq = "EQ",
	dynamics = "Dynamics",
	input = "Input",
}

-- Device page selector items used to mirror the active device page back into
-- Remote so Reason can keep its page selection state aligned with the codec UI.
local DEVICE_PAGE_SELECTOR_BANKS = {
    [1] = {
        slots = {
            [1] = "select_device_page_1",
            [2] = "select_device_page_2",
            [3] = "select_device_page_3",
            [4] = "select_device_page_4",
            [5] = "select_device_page_5",
            [6] = "select_device_page_6",
            [7] = "select_device_page_7",
        },
        inactive = "select_device_page_inactive",
    },

    [2] = {
        slots = {
            [1] = "select_device_page2_1",
            [2] = "select_device_page2_2",
            [3] = "select_device_page2_3",
            [4] = "select_device_page2_4",
            [5] = "select_device_page2_5",
            [6] = "select_device_page2_6",
            [7] = "select_device_page2_7",
        },
        inactive = "select_device_page2_inactive",
    },

    [3] = {
        slots = {
            [1] = "select_device_page3_1",
            [2] = "select_device_page3_2",
            [3] = "select_device_page3_3",
            [4] = "select_device_page3_4",
            [5] = "select_device_page3_5",
            [6] = "select_device_page3_6",
            [7] = "select_device_page3_7",
        },
        inactive = "select_device_page3_inactive",
    },
}

-- Human-readable page labels for each registered device.
local DEVICE_PAGE_LABELS = {
    default = { "Page 1" },

	-- DEVICE_PAGE_LABELS_BEGIN
	-- DEVICE_PAGE_LABELS_END
}

local get_focused_channel_name

local function get_selected_device_icon()
	local icon_token = STATE.state["device_icon"] or ""
	return ICON[icon_token] or ICON.CIRCLE_WAVEFORM
end

-- Screen rendering policy by active context mode.
local SCREEN_CONTEXT_SPECS = {
	transport = {
		line1 = function()
			return "Transport"
		end,
		line2 = function()
			return ""
		end,
		icon = function()
			return ICON.PLAYLIST
		end,
	},
	master = {
		line1 = function()
			return STATE.selected_track_name ~= "" and STATE.selected_track_name or "Master Section"
		end,
		line2 = function()
			return get_focused_channel_name()
		end,
		icon = function()
			return ICON.FADERS
		end,
	},
	mixer = {
		line1 = function()
			return STATE.selected_track_name ~= "" and STATE.selected_track_name or "Mixer"
		end,
		line2 = function()
			return "Mix Channel"
		end,
		icon = function()
			return ICON.CROSSFADE
		end,
	},
	device = {
		line1 = function()
			return STATE.selected_track_name ~= "" and STATE.selected_track_name or "Device"
		end,
		line2 = function()
        	return STATE.selected_device ~= "" and STATE.selected_device or "Device"
		end,
		icon = function()
			return get_selected_device_icon()
		end,
	},
}

local function get_mixer_page_label(page)
	return MIXER_PAGE_LABELS[page] or page
end

local function get_device_page_labels(device_name)
	return DEVICE_PAGE_LABELS[device_name] or DEVICE_PAGE_LABELS.default
end

local function get_device_page_order(device_name)
	local pages = get_device_page_labels(device_name)
	local order = {}

	for i = 1, #pages do
		order[i] = i
	end

	return order
end

local function get_device_page_label(device_name, page)
	local pages = get_device_page_labels(device_name)
	return pages[page] or ("Page " .. tostring(page))
end

local function get_context_screen_spec(context_mode)
	return SCREEN_CONTEXT_SPECS[context_mode] or SCREEN_CONTEXT_SPECS.device
end
