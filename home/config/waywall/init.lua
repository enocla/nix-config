-- waywall config for MCSR (Linux stand-in for Toolscreen).
-- Docs: https://tesselslate.github.io/waywall/
-- Hot-reloads on save. Every coordinate below is in render pixels, which is
-- 3840x2160 because of window.fullscreen_width/height (niri scales HDMI-A-1
-- by 1.5 and waywall ignores display scaling). Coordinates only line up
-- while waywall is fullscreen; a niri window rule opens it fullscreen
-- (home/programs/niri/niri.nix), and Ctrl+Shift+F toggles it.

local waywall = require("waywall")
local helpers = require("waywall.helpers")

local cfg_dir = os.getenv("HOME") .. "/.config/waywall"

-- Screen (render) size
local SCREEN_W, SCREEN_H = 3840, 2160

-- Resolutions
local THIN_W, THIN_H = 350, SCREEN_H -- full height; pie needs >= ~346 wide
local WIDE_W, WIDE_H = SCREEN_W, 500 -- high-FPS planar view
local TALL_W, TALL_H = 384, 16384 -- eye measuring (max allowed height)

local config = {
    input = {
        layout = "us",
        -- No F row: Tab acts as F3 everywhere (Tab+C, Tab+F, Shift+Tab for
        -- the pie chart, Tab+Esc). Tab's own bind (player list) is unused.
        -- Remaps are single-step: Right Shift sends a real Tab, not F3.
        remaps = {
            ["TAB"] = "F3",
            ["RIGHTSHIFT"] = "TAB",
        },
        repeat_rate = 40,
        repeat_delay = 300,

        sensitivity = 1.0,
        raw_sensitivity = 1.0,
        confine_pointer = false,
    },
    theme = {
        background = "#000000ff",
        ninb_anchor = "topright",
        ninb_opacity = 1.0,
    },
    window = {
        fullscreen_width = SCREEN_W,
        fullscreen_height = SCREEN_H,
    },
    experimental = {
        tearing = false,
    },
}

--------------------------------------------------------------------------------
-- Eye measuring: magnify the 60x580 strip around the crosshair of the tall
-- resolution onto the left side of the screen, with a pixel grid overlay.
-- The overlay marks yaw offsets in 0.01 deg steps (+1, -1, ...; depends on
-- FOV; generated for FOV 30): see ./gen_overlay.py --help.
--------------------------------------------------------------------------------
local MEASURE_SRC = { x = (TALL_W / 2) - 30, y = (TALL_H / 2) - 290, w = 60, h = 580 }
local MEASURE_DST = { x = 54, y = (SCREEN_H / 2) - 400, w = 1620, h = 800 }

helpers.res_mirror({ src = MEASURE_SRC, dst = MEASURE_DST }, TALL_W, TALL_H)
helpers.res_image(cfg_dir .. "/measuring_overlay.png", { dst = MEASURE_DST, depth = 1 }, TALL_W, TALL_H)

--------------------------------------------------------------------------------
-- Thin: entity counter and pie chart magnified on the left of the thin strip
-- (the strip spans x = 1745..2095). Open them with Shift+Tab (= Shift+F3).
--------------------------------------------------------------------------------
local THIN_X = (SCREEN_W - THIN_W) / 2
local SIDE_RIGHT = THIN_X - 60 -- right edge of the side panel, 60px gap

-- Pie chart + percentage list. 1.16 draws these in framebuffer pixels: pie
-- centred at (W-170, H-320) with radius 160x80, title 96px above the centre,
-- one 8px line per entry from 100px below it. 3x scale.
local PIE_SRC = { x = 0, y = THIN_H - 424, w = THIN_W, h = 330 }
local PIE_SCALE = 3
local PIE_DST = {
    x = SIDE_RIGHT - PIE_SRC.w * PIE_SCALE,
    y = SCREEN_H - 70 - PIE_SRC.h * PIE_SCALE,
    w = PIE_SRC.w * PIE_SCALE,
    h = PIE_SRC.h * PIE_SCALE,
}
helpers.res_mirror({ src = PIE_SRC, dst = PIE_DST }, THIN_W, THIN_H)

-- Entity counter: the digits of F3's "E: 12/80" line (5th line, GUI scale 1
-- at this width, x = 2 + width("E: ")). 8x scale. Shown raw for now; once it
-- lines up, add this to isolate the digits (F3 text is 0xE0E0E0 in 1.16.1):
--   color_key = { input = "#e0e0e0", output = "#ffffff" },
local ECOUNT_SRC = { x = 13, y = 37, w = 37, h = 9 }
local ECOUNT_SCALE = 8
helpers.res_mirror({
    src = ECOUNT_SRC,
    dst = {
        x = PIE_DST.x,
        y = PIE_DST.y - 40 - ECOUNT_SRC.h * ECOUNT_SCALE,
        w = ECOUNT_SRC.w * ECOUNT_SCALE,
        h = ECOUNT_SRC.h * ECOUNT_SCALE,
    },
}, THIN_W, THIN_H)

--------------------------------------------------------------------------------
-- Ninjabrain Bot runs inside waywall as an overlay (anchored top right).
-- waywall treats the first window that appears as Minecraft and kills it if
-- it is X11, so wait for Minecraft's first state update before starting it.
--------------------------------------------------------------------------------
local function start_ninb()
    waywall.exec(cfg_dir .. "/ninb.sh")
end

local ninb_started = false
waywall.listen("state", function()
    if ninb_started then
        return
    end
    ninb_started = true
    start_ninb()
    waywall.show_floating(true)
end)

--------------------------------------------------------------------------------
-- Keybinds ("*-" = fire whatever modifiers are held). Resolution binds only
-- fire in-world and unpaused (needs the State Output mod, which your pack
-- has); otherwise the key passes through to the game.
--------------------------------------------------------------------------------
config.actions = {
    ["*-Alt_L"] = helpers.ingame_only(helpers.toggle_res(THIN_W, THIN_H)),
    ["*-B"] = helpers.ingame_only(helpers.toggle_res(WIDE_W, WIDE_H)),
    ["*-Z"] = helpers.ingame_only(helpers.toggle_res(TALL_W, TALL_H)),

    -- Show/hide Ninjabrain Bot (shown automatically once it starts).
    ["*-apostrophe"] = helpers.toggle_floating,
    -- Relaunch Ninjabrain Bot if you closed it.
    ["Ctrl-Shift-N"] = start_ninb,

    -- niri opens waywall fullscreen; this is just a manual toggle.
    ["Ctrl-Shift-F"] = waywall.toggle_fullscreen,
}

return config
