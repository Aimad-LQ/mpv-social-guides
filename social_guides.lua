-- social_guides for mpv
-- Author: Aimad-LQ
-- Licensed under the MIT License
-- https://github.com/Aimad-LQ

-- Load required mpv modules
local mp = require 'mp'
local utils = require 'mp.utils'
local assdraw = require 'mp.assdraw'
local options = require 'mp.options'

-- Default options (Overridden by social_guides.conf)
local opts = {
    guide_scale = 1.0,
    global_margin = 80,
    mask_opacity_pct = 70,
    grid_opacity_pct = 40,
    margin_opacity_pct = 100,
    border_style = "solid",
    grid_style = "dashed",
    thickness_grid = 1.0,
    thickness_out = 1.5,
    text_size = 22,
    text_offset_y = 25,
    default_theme = 1,
    auto_scale = true,
    reference_height = 1080
}

options.read_options(opts, "social_guides")

-- Internal state
local overlay = mp.create_osd_overlay("ass-events")
local ratio_idx = 1
local guide_idx = 1
local theme_idx = opts.default_theme
local saved_guide_idx = 2

-- Definitions (Themes, Ratios, Guides)
local themes = {
    {border="FF0000", grid="FFFFFF", mask="000000", text="FFFFFF", text_bg="000000"},
    {border="FF0000", grid="00FFFF", mask="000000", text="FFFFFF", text_bg="000000"},
    {border="00FFFF", grid="FF00FF", mask="000000", text="FFFFFF", text_bg="000000"}
}

local ratios = {
    {name = "2.40:1 (Cinematic)", ratio = 2.40},
    {name = "16:9 (Wide)", ratio = 16/9},         -- ~1.77
    {name = "4:3 (Standard)", ratio = 4/3},       -- ~1.33
    {name = "3:4 (Classic Portrait)", ratio = 3/4}, -- 0.75
    {name = "9:16 (Vertical)", ratio = 9/16}      -- ~0.56
}

local guides = {
    "Off", 
    "Rule of Thirds", 
    "Golden Ratio (Phi Grid)", 
    "Social Media UI (Reels)",
    "Safe Zones",
    "Symmetry & Center",
    "Golden Triangles (Descending)", 
    "Golden Triangles (Ascending)", 
    "Leading Lines", 
    "Dynamic Symmetry",
    "Margin Only"
}

-- Utility functions
local function get_effective_dims(osd)
    local rot = (mp.get_property_number("video-out-params/rotate")
              or mp.get_property_number("video-params/rotate")
              or mp.get_property_number("video-rotate")
              or 0) % 360
    local raw_dw = mp.get_property_number("video-out-params/dw")
                or mp.get_property_number("video-params/dw")
                or mp.get_property_number("video-params/w")
                or (osd and osd.w)
    local raw_dh = mp.get_property_number("video-out-params/dh")
                or mp.get_property_number("video-params/dh")
                or mp.get_property_number("video-params/h")
                or (osd and osd.h)
    if not (raw_dw and raw_dh and raw_dw > 0 and raw_dh > 0) then
        return nil, nil, rot
    end
    if rot == 90 or rot == 270 then
        return raw_dh, raw_dw, rot
    end
    return raw_dw, raw_dh, rot
end

local function pct_to_hex(pct)
    local val = math.floor(255 - (pct / 100 * 255))
    if val < 0 then val = 0 end
    if val > 255 then val = 255 end
    return string.format("%02X", val)
end

local function rgb_to_bgr(hex)
    if type(hex) ~= "string" or #hex ~= 6 then return hex end
    return string.sub(hex, 5, 6) .. string.sub(hex, 3, 4) .. string.sub(hex, 1, 2)
end

local function draw_styled_line(ass, x1, y1, x2, y2, style, ui_scale)
    ui_scale = ui_scale or 1.0
    if style == "solid" then
        ass:move_to(x1, y1) ass:line_to(x2, y2)
    else
        local dash = ((style == "dashed") and 15 or 4) * ui_scale
        local gap = ((style == "dashed") and 10 or 6) * ui_scale
        local dx, dy = x2 - x1, y2 - y1
        local dist = math.sqrt(dx*dx + dy*dy)
        if dist == 0 then return end
        
        local ux, uy = dx / dist, dy / dist
        local curr, draw = 0, true
        
        ass:move_to(x1, y1)
        while curr < dist do
            local step = draw and dash or gap
            if curr + step > dist then step = dist - curr end
            curr = curr + step
            local nx, ny = x1 + ux * curr, y1 + uy * curr
            
            if draw then ass:line_to(nx, ny) else ass:move_to(nx, ny) end
            draw = not draw
        end
    end
end

local function draw_rect_fill(ass, x1, y1, x2, y2)
    ass:move_to(x1, y1) ass:line_to(x2, y1) ass:line_to(x2, y2) ass:line_to(x1, y2) ass:line_to(x1, y1)
end

-- Main function to calculate and draw guides
function draw_guides()
    if guide_idx == 1 then
        overlay:remove()
        mp.commandv("script-message", "update-crop-ratio", "0")
        return
    end
    local osd = mp.get_property_native("osd-dimensions")
    if not osd or osd.w <= 0 or osd.h <= 0 then return end

    overlay.res_x, overlay.res_y = osd.w, osd.h
    local ass = assdraw.ass_new()
    local current_target = ratios[ratio_idx] or ratios[1]
    local target_ratio = current_target.ratio
    local t = themes[theme_idx]
    local cb, cg, cm, ct, cbg = rgb_to_bgr(t.border), rgb_to_bgr(t.grid), rgb_to_bgr(t.mask), rgb_to_bgr(t.text), rgb_to_bgr(t.text_bg)

    local v_dw, v_dh = get_effective_dims(osd)
    v_dw = v_dw or osd.w
    v_dh = v_dh or osd.h
    if v_dh == 0 then v_dh = 1 end
    local vid_aspect = v_dw / v_dh
    
    local vid_w, vid_h
    if (osd.w / osd.h) > vid_aspect then
        vid_h = osd.h
        vid_w = vid_h * vid_aspect
    else
        vid_w = osd.w
        vid_h = vid_w / vid_aspect
    end
    local cx, cy = osd.w / 2, osd.h / 2

    -- Calculate full composition dimensions
    local comp_w, comp_h
    if (vid_w / vid_h) > target_ratio then
        comp_h = vid_h * opts.guide_scale
        comp_w = comp_h * target_ratio
    else
        comp_w = vid_w * opts.guide_scale
        comp_h = comp_w / target_ratio
    end

    -- Dynamic UI scale factor based on actual composition dimensions (adapts to 4K / 2.5K / 2K / 1080p & rotation)
    local ui_scale = 1.0
    if opts.auto_scale then
        local ref_dim = math.min(comp_w, comp_h)
        ui_scale = math.max(0.35, ref_dim / (opts.reference_height or 1080))
    end

    local cur_margin = opts.global_margin * ui_scale
    local cur_thickness_grid = opts.thickness_grid * ui_scale
    local cur_thickness_out = opts.thickness_out * ui_scale
    local cur_text_size = math.max(8, math.floor(opts.text_size * ui_scale + 0.5))
    local cur_text_offset_y = opts.text_offset_y * ui_scale

    local cx1, cy1, cx2, cy2 = cx - (comp_w / 2), cy - (comp_h / 2), cx + (comp_w / 2), cy + (comp_h / 2)
    
    -- Calculate inner dimensions with margin
    local g_w, g_h = math.max(1, comp_w - (cur_margin * 2)), math.max(1, comp_h - (cur_margin * 2))
    local x1, y1, x2, y2 = cx - (g_w / 2), cy - (g_h / 2), cx + (g_w / 2), cy + (g_h / 2)
    
    local mask_op, grid_op = pct_to_hex(opts.mask_opacity_pct), pct_to_hex(opts.grid_opacity_pct)
    local margin_op = pct_to_hex(opts.margin_opacity_pct)
    local g_name = guides[guide_idx]

    -- Draw grids (extending to full composition area)
    ass:new_event()
    ass:append(string.format("{\\pos(0,0)\\bord%s\\3c&H%s&\\1a&HFF&\\3a&H%s&}", cur_thickness_grid, cg, grid_op))
    ass:draw_start()

    local video_ratio = vid_w / vid_h
    if math.abs(video_ratio - target_ratio) > 0.01 then
      draw_styled_line(ass, cx1, cy1, cx2, cy1, "solid", ui_scale)
      draw_styled_line(ass, cx1, cy2, cx2, cy2, "solid", ui_scale)
      draw_styled_line(ass, cx1, cy1, cx1, cy2, "solid", ui_scale)
      draw_styled_line(ass, cx2, cy1, cx2, cy2, "solid", ui_scale)
    end

    if g_name == "Rule of Thirds" then
        draw_styled_line(ass, cx1+comp_w/3, cy1, cx1+comp_w/3, cy2, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx1+2*comp_w/3, cy1, cx1+2*comp_w/3, cy2, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx1, cy1+comp_h/3, cx2, cy1+comp_h/3, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx1, cy1+2*comp_h/3, cx2, cy1+2*comp_h/3, opts.grid_style, ui_scale)

    elseif g_name == "Golden Ratio (Phi Grid)" then
        draw_styled_line(ass, cx1+comp_w*0.38196, cy1, cx1+comp_w*0.38196, cy2, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx1+comp_w*0.61803, cy1, cx1+comp_w*0.61803, cy2, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx1, cy1+comp_h*0.38196, cx2, cy1+comp_h*0.38196, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx1, cy1+comp_h*0.61803, cx2, cy1+comp_h*0.61803, opts.grid_style, ui_scale)

    elseif g_name == "Social Media UI (Reels)" then
        if target_ratio <= 1 then
            local side_margin = comp_w * 0.15
            local top_margin = comp_h * 0.15
            local bottom_margin = comp_h * 0.25

            local safe_x1 = cx1 + side_margin
            local safe_y1 = cy1 + top_margin
            local safe_x2 = cx2 - side_margin
            local safe_y2 = cy2 - bottom_margin

            draw_styled_line(ass, safe_x1, safe_y1, safe_x2, safe_y1, "solid", ui_scale)
            draw_styled_line(ass, safe_x1, safe_y2, safe_x2, safe_y2, "solid", ui_scale)
            draw_styled_line(ass, safe_x1, safe_y1, safe_x1, safe_y2, "solid", ui_scale)
            draw_styled_line(ass, safe_x2, safe_y1, safe_x2, safe_y2, "solid", ui_scale)
            
        else
            local phone_w = comp_h * (9/16)
            local phone_x1 = cx - phone_w / 2
            local phone_x2 = cx + phone_w / 2
            
            draw_styled_line(ass, phone_x1, cy1, phone_x1, cy2, "solid", ui_scale)
            draw_styled_line(ass, phone_x2, cy1, phone_x2, cy2, "solid", ui_scale)

            local safe_x1 = phone_x1 + (phone_w * 0.15)
            local safe_x2 = phone_x2 - (phone_w * 0.15)
            local safe_y1 = cy1 + (comp_h * 0.15)
            local safe_y2 = cy2 - (comp_h * 0.25)

            draw_styled_line(ass, safe_x1, safe_y1, safe_x2, safe_y1, opts.grid_style, ui_scale)
            draw_styled_line(ass, safe_x1, safe_y2, safe_x2, safe_y2, opts.grid_style, ui_scale)
            draw_styled_line(ass, safe_x1, safe_y1, safe_x1, safe_y2, opts.grid_style, ui_scale)
            draw_styled_line(ass, safe_x2, safe_y1, safe_x2, safe_y2, opts.grid_style, ui_scale)
        end

    elseif g_name == "Safe Zones" then
        if target_ratio >= 1 then
            local w1, w2 = comp_h, comp_h*(4/3)
            draw_styled_line(ass, cx-w1/2, cy1, cx-w1/2, cy2, opts.grid_style, ui_scale)
            draw_styled_line(ass, cx+w1/2, cy1, cx+w1/2, cy2, opts.grid_style, ui_scale)
            if target_ratio >= (4/3)-0.01 then 
                draw_styled_line(ass, cx-w2/2, cy1, cx-w2/2, cy2, opts.grid_style, ui_scale)
                draw_styled_line(ass, cx+w2/2, cy1, cx+w2/2, cy2, opts.grid_style, ui_scale)
            end
        else
            local h1, h2, h3 = comp_w, comp_w*(4/3), comp_w*(14/9)
            draw_styled_line(ass, cx1, cy-h1/2, cx2, cy-h1/2, opts.grid_style, ui_scale)
            draw_styled_line(ass, cx1, cy+h1/2, cx2, cy+h1/2, opts.grid_style, ui_scale)
            if target_ratio <= (3/4)+0.01 then 
                draw_styled_line(ass, cx1, cy-h2/2, cx2, cy-h2/2, opts.grid_style, ui_scale)
                draw_styled_line(ass, cx1, cy+h2/2, cx2, cy+h2/2, opts.grid_style, ui_scale)
            end
            if target_ratio <= (9/14)+0.01 then 
                draw_styled_line(ass, cx1, cy-h3/2, cx2, cy-h3/2, opts.grid_style, ui_scale)
                draw_styled_line(ass, cx1, cy+h3/2, cx2, cy+h3/2, opts.grid_style, ui_scale)
            end
        end

    elseif g_name == "Symmetry & Center" then
        draw_styled_line(ass, cx, cy1, cx, cy2, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx1, cy, cx2, cy, opts.grid_style, ui_scale)

    elseif g_name == "Golden Triangles (Descending)" then
        draw_styled_line(ass, cx1, cy1, cx2, cy2, opts.grid_style, ui_scale) 
        local xd, yd = comp_w*(comp_h^2)/(comp_w^2+comp_h^2), comp_h^3/(comp_w^2+comp_h^2)
        draw_styled_line(ass, cx1, cy2, cx1+xd, cy1+yd, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx2, cy1, cx2-xd, cy2-yd, opts.grid_style, ui_scale)

    elseif g_name == "Golden Triangles (Ascending)" then
        draw_styled_line(ass, cx1, cy2, cx2, cy1, opts.grid_style, ui_scale) 
        local xd, yd = comp_w*(comp_h^2)/(comp_w^2+comp_h^2), comp_h^3/(comp_w^2+comp_h^2)
        draw_styled_line(ass, cx1, cy1, cx1+xd, cy2-yd, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx2, cy2, cx2-xd, cy1+yd, opts.grid_style, ui_scale)

    elseif g_name == "Leading Lines" then
        draw_styled_line(ass, cx1, cy1, cx2, cy2, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx2, cy1, cx1, cy2, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx1, cy, cx2, cy, opts.grid_style, ui_scale)

    elseif g_name == "Dynamic Symmetry" then
        draw_styled_line(ass, cx1, cy1, cx2, cy2, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx2, cy1, cx1, cy2, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx, cy1, cx, cy2, opts.grid_style, ui_scale) 
        draw_styled_line(ass, cx1, cy, cx2, cy, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx, cy1, cx2, cy, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx2, cy, cx, cy2, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx, cy2, cx1, cy, opts.grid_style, ui_scale)
        draw_styled_line(ass, cx1, cy, cx, cy1, opts.grid_style, ui_scale)
    end
    ass:draw_stop()

    -- Draw dark mask outside the margin area
    ass:new_event() ass:append(string.format("{\\pos(0,0)\\bord0\\1c&H%s&\\1a&H%s&}", cm, mask_op))
    ass:draw_start() draw_rect_fill(ass, -5000, -5000, osd.w + 5000, cy1) draw_rect_fill(ass, -5000, cy2, osd.w + 5000, osd.h + 5000) draw_rect_fill(ass, -5000, cy1, cx1, cy2) draw_rect_fill(ass, cx2, cy1, osd.w + 5000, cy2) ass:draw_stop()

    -- Draw outer border
    ass:new_event() ass:append(string.format("{\\pos(0,0)\\bord%s\\3c&H%s&\\3a&H%s&\\1a&HFF&}", cur_thickness_out, cb, margin_op))
    ass:draw_start() 
    draw_styled_line(ass, x1, y1, x2, y1, opts.border_style, ui_scale) -- Top
    draw_styled_line(ass, x1, y2, x2, y2, opts.border_style, ui_scale) -- Bottom
    draw_styled_line(ass, x1, y1, x1, y2, opts.border_style, ui_scale) -- Left
    draw_styled_line(ass, x2, y1, x2, y2, opts.border_style, ui_scale) -- Right
    ass:draw_stop()

    -- Draw info text
    ass:new_event() ass:pos(cx, y2 - cur_text_offset_y) ass:an(2)
    ass:append(string.format("{\\fs%d\\bord2\\1c&H%s&\\3c&H%s&\\b1}[%s] - %s", cur_text_size, ct, cbg, current_target.name, g_name))
       
    if guide_idx == 1 then
        mp.commandv("script-message", "update-crop-ratio", "0")
    else
        mp.commandv("script-message", "update-crop-ratio", tostring(target_ratio))
    end
    overlay.data = ass.text
    overlay:update()
end

-- Cycling and toggling functions
function cycle_ratio() ratio_idx = (ratio_idx % #ratios) + 1; if guide_idx == 1 then guide_idx = saved_guide_idx end; draw_guides() end

-- Cycle Forward (g)
function cycle_guide() 
    if guide_idx == 1 or guide_idx == #guides then 
        guide_idx = saved_guide_idx 
    else 
        guide_idx = guide_idx + 1
        if guide_idx >= #guides then guide_idx = 2 end
        saved_guide_idx = guide_idx 
    end
    draw_guides() 
end

-- Cycle Backward (Shift+g)
function cycle_guide_back()
    if guide_idx == 1 or guide_idx == #guides then
        guide_idx = saved_guide_idx
    else
        guide_idx = guide_idx - 1
        if guide_idx < 2 then guide_idx = #guides - 1 end
        saved_guide_idx = guide_idx
    end
    draw_guides()
end

function cycle_theme() if guide_idx ~= 1 then theme_idx = (theme_idx % #themes) + 1; draw_guides() end end

function disable_guides() 
    if guide_idx ~= 1 then 
        if guide_idx ~= #guides then saved_guide_idx = guide_idx end
        guide_idx = 1 
    else 
        guide_idx = saved_guide_idx 
    end
    draw_guides() 
end

-- Toggle Margin Only mode
function toggle_margin_only()
    if guide_idx == #guides then
        guide_idx = saved_guide_idx
    else
        if guide_idx ~= 1 then 
            saved_guide_idx = guide_idx 
        end
        guide_idx = #guides
    end
    draw_guides()
end

-- Auto-detect correct aspect ratio (handles vo=gpu-next rotation)
local function auto_detect_ratio()
    local osd = mp.get_property_native("osd-dimensions")
    local v_dw, v_dh = get_effective_dims(osd)
    if not (v_dw and v_dh and v_dh > 0) then return end

    local actual_ratio = v_dw / v_dh
    local best_match_idx, min_diff = 1, math.huge
    for i, r in ipairs(ratios) do
        local diff = math.abs(actual_ratio - r.ratio)
        if diff < min_diff then min_diff = diff; best_match_idx = i end
    end
    ratio_idx = best_match_idx
    draw_guides()
end

-- uosc menu integration
local function open_uosc_menu()
    local menu = {
        type = "social_guides_menu",
        title = "Composition Guides",
        items = {}
    }
    for i=1, #guides - 1 do
        table.insert(menu.items, {
            title = guides[i],
            value = "script-message set-social-guide " .. tostring(i),
            active = (i == guide_idx) 
        })
    end
    local json = utils.format_json(menu)
    mp.commandv("script-message-to", "uosc", "open-menu", json)
end

local function open_ratio_menu()
    local menu = {
        type = "social_ratio_menu",
        title = "Guides Aspect Ratio",
        items = {}
    }
    for i=1, #ratios do
        table.insert(menu.items, {
            title = ratios[i].name,
            value = "script-message set-social-ratio " .. tostring(i),
            active = (i == ratio_idx)
        })
    end
    local json = utils.format_json(menu)
    mp.commandv("script-message-to", "uosc", "open-menu", json)
end

-- Event hooks and keybindings
mp.register_script_message("set-social-guide", function(idx)
    guide_idx = tonumber(idx) or guide_idx
    if guide_idx ~= 1 then
        saved_guide_idx = guide_idx
    end
    draw_guides()
end)

mp.register_script_message("set-social-ratio", function(idx)
    ratio_idx = tonumber(idx) or ratio_idx
    if guide_idx == 1 then
        guide_idx = saved_guide_idx
    end
    draw_guides()
end)

mp.register_script_message("open-ratio-menu", open_ratio_menu)

mp.register_event("shutdown", function() if overlay then overlay:remove() end end)

-- Keybindings 
mp.add_key_binding("g", "cycle-composition-guide", cycle_guide)               
mp.add_key_binding("shift+g", "cycle-composition-guide-back", cycle_guide_back)
mp.add_key_binding("alt+g", "disable-guides", disable_guides)
mp.add_key_binding("ctrl+g", "cycle-aspect-ratio", cycle_ratio)
mp.add_key_binding("ctrl+alt+r", "open-ratio-menu", open_ratio_menu)
mp.add_key_binding("alt+shift+g", "cycle-color-theme", cycle_theme)
mp.add_key_binding("ctrl+shift+g", "open-guides-menu", open_uosc_menu)
mp.add_key_binding("ctrl+alt+g", "toggle-margin-only", toggle_margin_only)

mp.observe_property("osd-dimensions", "native", draw_guides)
mp.observe_property("video-params", "native", auto_detect_ratio)
mp.observe_property("video-out-params", "native", function()
    auto_detect_ratio()
    draw_guides()
end)
mp.observe_property("video-rotate", "number", function()
    auto_detect_ratio()
    draw_guides()
end)