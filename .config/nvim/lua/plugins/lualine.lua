-- lualine: statusline with matugen theme

-- Helpers

local colors_path = vim.fn.stdpath("config") .. "/colors.json"

local function load_colors()
  local f = io.open(colors_path, "r")
  if not f then
    return {}
  end
  local ok, colors = pcall(vim.json.decode, f:read("*a"))
  f:close()
  if not ok or type(colors) ~= "table" then
    return {}
  end
  return colors
end

local function build_theme()
  local c = load_colors()
  -- local bg = c.background or "#111418"
  local bg = "none"
  local primary = c.primary or "#a0cafd"
  local tertiary = c.tertiary or "#d7bee4"
  local secondary = c.secondary or "#bbc7db"
  local on_surface_variant = c.on_surface_variant or "#c3c6cf"

  local red = c.red or "#ffb4ab"
  local blue = c.blue or "#e0bbde"
  local cyan = c.cyan or "#b1cbcf"
  -- local magent = c.magent or "#b9c3ff"
  -- local yellow = c.yellow or "#c0c6dc"
  -- local green = c.green or "#b0c6ff"

  local base = {
    b = { fg = on_surface_variant, bg = bg }, -- filename / macro
    c = { fg = on_surface_variant, bg = bg }, -- branch / diff
    x = { fg = on_surface_variant, bg = bg }, -- diagnostics / LSP
    y = { fg = on_surface_variant, bg = bg }, -- cwd
    z = { fg = primary, bg = bg }, -- progress
  }

  local function with_mode(fg)
    return vim.tbl_extend("force", base, {
      a = { fg = fg, bg = bg, gui = "bold" }, -- MODE
    })
  end

  return {
    normal = with_mode(primary),
    insert = with_mode(blue),
    visual = with_mode(red),
    replace = with_mode(tertiary),
    command = with_mode(secondary),
    terminal = with_mode(cyan),
    inactive = {
      a = { fg = on_surface_variant, bg = bg },
      b = { fg = on_surface_variant, bg = bg },
      c = { fg = on_surface_variant, bg = bg },
    },
  }
end

local function get_icon()
  local name = vim.fn.expand("%:t")
  local ok, devicons = pcall(require, "nvim-web-devicons")
  if ok then
    local icon = devicons.get_icon(name)
    if icon then
      return icon
    end
  end
  return "󰈚"
end

local function icon_color()
  return { fg = load_colors().primary or "#a0cafd" }
end

local function get_filename()
  local path = vim.api.nvim_buf_get_name(0)
  return (path == "" and "Empty") or path:match("([^/\\]+)[/\\]*$")
end

local function get_status_icon()
  if vim.bo.readonly then
    return "󰈡"
  elseif vim.bo.modified then
    return ""
  elseif vim.api.nvim_buf_get_name(0) ~= "" then
    return "✓"
  end
  return ""
end

local function status_icon_color()
  local c = load_colors()
  if vim.bo.readonly then
    return { fg = c.red or "#ffb4ab" }
  elseif vim.bo.modified then
    return { fg = c.tertiary or "#d7bee4" }
  elseif vim.api.nvim_buf_get_name(0) ~= "" then
    return { fg = c.primary or "#a0cafd" }
  end
  return { fg = c.on_surface_variant or "#c3c6cf" }
end

local function get_lsp_client()
  local bufnr = vim.api.nvim_get_current_buf()

  for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
    return " " .. client.name
  end

  return ""
end

local function get_cwd()
  return "󰉋 " .. vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
end

require("lualine").setup({
  options = {
    disabled_filetypes = { statusline = { "snacks_dashboard" } },
    icons_enabled = true,
    -- theme = require("matugen").lualine(),
    theme = build_theme(),
    component_separators = { left = "", right = "" },
    section_separators = { left = " ", right = " " },
    always_divide_middle = true,
    globalstatus = true,
  },
  sections = {
    lualine_a = {
      { "mode", icon = "", separator = { left = "", right = "" }, padding = { left = 0, right = 1 } },
    },
    lualine_b = {
      "macro_recording",
      { get_icon, color = icon_color, padding = { left = 1, right = 0 } },
      { get_filename, padding = { left = 1, right = 1 } },
      { get_status_icon, color = status_icon_color, padding = { left = 0, right = 1 } },
    },
    lualine_c = {
      { "branch", icon = " " },
      { "diff", symbols = { added = " ", modified = " ", removed = " " } },
    },
    lualine_x = {
      { "diagnostics", symbols = { error = " ", warn = " ", info = " ", hint = "󰌵 " } },
      get_lsp_client,
    },
    lualine_y = {
      { get_cwd, padding = { left = 1, right = 1 } },
    },
    lualine_z = {
      { "progress", icon = "", separator = { left = "", right = "" }, padding = { left = 1, right = 0 } },
    },
  },
  inactive_sections = {
    lualine_a = {},
    lualine_b = {},
    lualine_c = { "filename" },
    lualine_x = { "location" },
    lualine_y = {},
    lualine_z = {},
  },
})

-- Reload theme when matugen reloads colors.
vim.api.nvim_create_autocmd("User", {
  pattern = "MatugenReloaded",
  -- callback = function()
  --   require("lualine").setup({ options = { theme = require("matugen").lualine() } })
  -- end,

  callback = function()
    require("lualine").setup({ options = { theme = build_theme() } })
  end,
})
