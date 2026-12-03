-- mini.nvim: utility modules. <leader>e keymap lives in lua/plugins/keymaps.lua.

require("mini.ai").setup({})
require("mini.comment").setup({})
require("mini.move").setup({})
require("mini.surround").setup({})
require("mini.indentscope").setup({})
require("mini.pairs").setup({})
require("mini.trailspace").setup({})
require("mini.bufremove").setup({})
require("mini.cursorword").setup({ delay = 1000 })
require("mini.files").setup({})

local diff = require("mini.diff")

diff.setup({
  view = { style = "number" },
  -- In a Git repo: diff against the index (apply = stage).
  -- Elsewhere: diff against the last save, so it works outside Git too.
  source = { diff.gen_source.git(), diff.gen_source.save() },
  mappings = {
    goto_next = "]c",
    goto_prev = "[c",
  },
})

-- <Esc> closes MiniFiles; buffer-local, so it stays here.
vim.api.nvim_create_autocmd("User", {
  pattern = "MiniFilesBufferCreate",
  callback = function(args)
    vim.keymap.set("n", "<Esc>", function()
      require("mini.files").close()
    end, { buffer = args.data.buf_id, desc = "Close MiniFiles" })
  end,
})

local hipatterns = require("mini.hipatterns")

hipatterns.setup({
  highlighters = {
    -- #RGB #RRGGBB #RRGGBBAA
    hex = {
      pattern = "#%x%x%x%x?%x?%x?%x?%x?",
      group = function(_, match)
        local hex = match

        -- convert #RRGGBBAA -> #RRGGBB
        if #hex == 9 then
          hex = hex:sub(1, 7)
        end

        return hipatterns.compute_hex_color_group(hex, "bg")
      end,
    },

    rgb = {
      pattern = "rgba?%([%d%s%.,]+%)",
      group = function(_, match)
        local r, g, b = match:match("rgba?%((%d+),%s*(%d+),%s*(%d+)")

        if not r then
          return nil
        end

        local hex = string.format("#%02x%02x%02x", tonumber(r), tonumber(g), tonumber(b))

        return hipatterns.compute_hex_color_group(hex, "bg")
      end,
    },
  },
})
