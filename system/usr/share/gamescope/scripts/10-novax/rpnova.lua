gamescope.config.known_displays.rpnova = {
    pretty_name = "Retroid Pocket Nova",
    -- Display P3, the panel's nominal gamut
    colorimetry = {
        r = { x = 0.6800, y = 0.3200 },
        g = { x = 0.2650, y = 0.6900 },
        b = { x = 0.1500, y = 0.0600 },
        w = { x = 0.3127, y = 0.3290 }
    },
    matches = function(display)
        -- The panel has no EDID, the session names it
        if display.internal and display.device_id == "rpnova" and not display.has_edid then
            return 6000
        end
        return -1
    end
}
