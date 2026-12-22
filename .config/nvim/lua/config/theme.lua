-- Custom highlights: colors from colors.json, disable undercurl, clear diagnostic virtual text background.
-- Loaded after require("plugins") in init.lua so colorschemes cannot override it.

local M = {}

-- colors.json is re-read on every apply(), so matugen updates need no restart.
local colors_path = vim.fn.stdpath("config") .. "/colors.json"

local function load_colors()
  local file = io.open(colors_path, "r")
  if not file then
    return {}
  end

  local content = file:read("*a")
  file:close()

  local ok, colors = pcall(vim.json.decode, content)
  if not ok or type(colors) ~= "table" then
    return {}
  end

  return colors
end

-- Merge into the existing definition so fg-only overrides keep the palette's bg.
local function set_hl(name, hl)
  local current = vim.api.nvim_get_hl(0, { name = name, link = false })
  vim.api.nvim_set_hl(0, name, vim.tbl_extend("force", current, hl))
end

local function apply_highlights(colors)
  -- Background is overridden at the palette level in plugins/matugen.lua.
  -- Only custom groups that matugen does not define need it here.
  local bg = colors.background or colors.surface

  local groups = {

    -- transparent background
    Normal = { bg = "NONE" },
    NormalNC = { bg = "NONE" },
    SignColumn = { bg = "NONE" },
    EndOfBuffer = { bg = "NONE" },
    MsgArea = { bg = "NONE" },
    FoldColumn = { bg = "NONE" },
    StatusLine = { bg = "NONE" },
    StatusLineNC = { bg = "NONE" },

    -- Visual
    vim.api.nvim_set_hl(0, "Visual", { bg = colors.surface_variant, fg = colors.on_surface }),

    -- tiny-cmdline
    TinyCmdlineBorder = { fg = colors.outline },
    TinyCmdlineNormal = { fg = colors.on_surface, bg = bg },

    -- blink.cmp
    BlinkCmpMenu = { fg = colors.on_surface },
    BlinkCmpMenuBorder = { fg = colors.outline },
    BlinkCmpMenuSelection = { fg = colors.primary, bg = colors.surface_container_low },
    BlinkCmpScrollBarThumb = { bg = colors.outline },
    BlinkCmpGhostText = { fg = colors.outline_variant },
    BlinkCmpDoc = { fg = colors.on_surface },
    BlinkCmpDocBorder = { fg = colors.outline },
    BlinkCmpDocSeparator = { fg = colors.outline },

    -- floating windows
    NormalFloat = { fg = colors.on_surface },
    FloatBorder = { fg = colors.outline },
    FloatTitle = { fg = colors.on_primary, bold = true },

    -- number
    LineNr = { fg = colors.outline_dark },

    -- comment
    Comment = { fg = colors.outline_dark },
    ["@comment"] = { link = "Comment" },

    -- message separator
    MsgSeparator = { fg = colors.outline_variant, bg = bg },

    -- telescope
    TelescopeBorder = { fg = colors.outline },
    TelescopeSelection = { bg = colors.surface_container_low },

    -- mini.files
    MiniFilesBorder = { fg = colors.outline },
    MiniFilesNormal = { fg = colors.primary },
    MiniFilesTitle = { fg = colors.primary },
    MiniFilesTitleFocused = { fg = colors.tertiary },
    MiniFilesCursorLine = { bg = colors.surface_container_low },

    -- -- message
    -- WarningMsg = { fg = colors.cyan },
    -- MoreMsg = { fg = colors.blue },
    -- OkMsg = { fg = colors.green },
    -- ErrorMsg = { fg = colors.error },

    -- mini.diff
    MiniDiffSignAdd = { fg = "#a6d189" },
    MiniDiffSignChange = { fg = "#ef9f76" },
    MiniDiffSignDelete = { fg = "#e78284" },

    -- gitsigns
    GitSignsAdd = { link = "MiniDiffSignAdd" },
    GitSignsChange = { link = "MiniDiffSignChange" },
    GitSignsDelete = { link = "MiniDiffSignDelete" },
  }

  for name, hl in pairs(groups) do
    set_hl(name, hl)
  end
end

local function disable_undercurl()
  for name, hl in pairs(vim.api.nvim_get_hl(0, {})) do
    if hl.undercurl and not hl.link then
      hl.undercurl = false
      hl.underline = true
      vim.api.nvim_set_hl(0, name, hl)
    end
  end
end

local diagnostic_virtual_groups = {
  "DiagnosticVirtualTextError",
  "DiagnosticVirtualTextWarn",
  "DiagnosticVirtualTextInfo",
  "DiagnosticVirtualTextHint",
  "DiagnosticVirtualTextOk",
  "DiagnosticVirtualLinesError",
  "DiagnosticVirtualLinesWarn",
  "DiagnosticVirtualLinesInfo",
  "DiagnosticVirtualLinesHint",
  "DiagnosticVirtualLinesOk",
}

local function clear_diagnostic_bg()
  for _, group in ipairs(diagnostic_virtual_groups) do
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    vim.api.nvim_set_hl(0, group, {
      fg = hl.fg,
      bg = "NONE",
      italic = hl.italic,
    })
  end
end

function M.apply()
  local colors = load_colors()
  apply_highlights(colors)
  disable_undercurl()
  clear_diagnostic_bg()
end

-- Re-apply on colorscheme change or when matugen reloads colors.
local augroup = vim.api.nvim_create_augroup("UserTheme", { clear = true })
vim.api.nvim_create_autocmd("ColorScheme", { group = augroup, callback = M.apply })
vim.api.nvim_create_autocmd("User", {
  group = augroup,
  pattern = "MatugenReloaded",
  callback = M.apply,
})

M.apply()

return M
