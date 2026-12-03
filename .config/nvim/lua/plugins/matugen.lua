-- matugen: generate color palette from wallpaper into colors.json; theme reads it back.

local colors_path = vim.fn.stdpath("config") .. "/colors.json"

local function read_colors()
  local file = io.open(colors_path, "r")
  if not file then
    return nil
  end

  local ok, colors = pcall(vim.json.decode, file:read("*a"))
  file:close()

  if not ok or type(colors) ~= "table" then
    return nil
  end

  return colors
end

-- Palette keys that paint UI surfaces. Overriding them keeps every background
-- on colors.json's "background" instead of patching highlight groups one by one.
-- Selection/cursor/diff keys (base3, base4, base5, diff_*) stay derived.
local BACKGROUND_KEYS = { "bg", "base0", "base1", "base2", "bg_alt", "sidebar_bg" }

-- Read the raw surface colors from colors.json. Values are used as-is so the
-- hex matches the terminal exactly (no OKLCH round-trip from brightness/contrast).
local function surface_colors()
  local colors = read_colors() or {}
  local bg = colors.background or colors.surface
  local cursorline = colors.surface_container_low or colors.surface_container or bg
  local surface_container = colors.surface_container or colors.surface_container_low

  return { bg = bg, cursorline = cursorline, surface_container = surface_container }
end

local function build_overrides(surface)
  local overrides = {}

  if surface.bg then
    for _, key in ipairs(BACKGROUND_KEYS) do
      overrides[key] = surface.bg
    end
  end

  if surface.cursorline then
    overrides.hl_line = surface.cursorline
  end

  if surface.surface_container then
    overrides["base3"] = surface.surface_container
  end

  return overrides
end

local matugen = require("matugen")
local surface = surface_colors()

matugen.setup({
  colors_path = colors_path,
  watch = true,
  brightness = 0,
  contrast = -0.05,
  sidebar_brightness = 0,
  harmonize = 15,
  min_contrast = 0.45,
  overrides = build_overrides(surface),
})

-- matugen reloads colors.json on wallpaper change, but overrides are fixed at
-- setup time. Refresh them and reload once when a surface color actually
-- changes; the comparison prevents a reload loop.
local last_surface = surface

vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("MatugenBackground", { clear = true }),
  pattern = "MatugenReloaded",
  callback = function()
    local current = surface_colors()
    if current.bg == last_surface.bg and current.cursorline == last_surface.cursorline then
      return
    end

    last_surface = current
    local overrides = matugen._config.overrides or {}
    for key, value in pairs(build_overrides(current)) do
      overrides[key] = value
    end
    matugen._config.overrides = overrides
    matugen.load()
  end,
})

vim.cmd.colorscheme("matugen")
