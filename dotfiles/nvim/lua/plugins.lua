vim.pack.add({
  { src = "https://codeberg.org/evergarden/nvim.git",       name = "evergarden" },
  { src = "https://github.com/nvim-lua/plenary.nvim" },
  { src = "https://github.com/nvim-telescope/telescope.nvim" },
  { src = "https://github.com/nvim-mini/mini.pairs" },
  { src = "https://github.com/nvim-mini/mini.statusline" },
  { src = "https://github.com/stevearc/oil.nvim" },
  { src = "https://github.com/folke/which-key.nvim" },
  { src = "https://github.com/rafamadriz/friendly-snippets" },
  { src = "https://github.com/Saghen/blink.cmp",            version = "v1.7.0" },
  { src = "https://github.com/lewis6991/gitsigns.nvim" },
  { src = "https://github.com/zk-org/zk-nvim" },
  { src = "https://github.com/stevearc/conform.nvim" },
  { src = "https://github.com/direnv/direnv.vim" }
})

require("evergarden").setup({
  theme = {
    variant = "fall", -- "winter"|"fall"|"spring"|"summer"
    accent = "green",
  },
  editor = {
    transparent_background = false,
    sign = { color = "none" },
    float = {
      color = "mantle",
      solid_border = false,
    },
    completion = {
      color = "surface0",
    },
  },
})
vim.cmd.colorscheme("evergarden")

require("telescope").setup({
  defaults = {
    path_display = { "filename_first" },
  },
})
require("mini.pairs").setup()
require("mini.statusline").setup({
  content = {
    active = function()
      local mode, mode_hl = MiniStatusline.section_mode({ trunc_width = 120 })
      local git = MiniStatusline.section_git({ trunc_width = 75, icon = vim.fn.nr2char(0xe725) .. " " })
      local filetype = vim.bo.filetype ~= "" and vim.bo.filetype or "no ft"
      local filename = "%f"
      local full = vim.api.nvim_buf_get_name(0)
      if vim.bo.filetype == "oil" then
        full = require("oil").get_current_dir() or ""
      end
      if full ~= "" then
        local root = vim.fs.root(full, ".git")
        if root then
          filename = vim.fn.fnamemodify(full, ":p"):sub(#root + 2)
        end
      end
      local location = vim.fn.nr2char(0xf0224) .. " " .. vim.fn.line("$") -- total line count
      local cwd = vim.fn.nr2char(0xf07b) .. " " .. vim.fn.fnamemodify(vim.fn.getcwd(), ":t")

      return MiniStatusline.combine_groups({
        { hl = mode_hl,                  strings = { mode } },
        "%<", -- truncation point
        { hl = "MiniStatuslineFilename", strings = { cwd } },
        { hl = "MiniStatuslineDevinfo",  strings = { git } },
        { hl = "MiniStatuslineFilename", strings = { filename } },
        "%=", -- right align everything after this
        { hl = "MiniStatuslineFileinfo", strings = { filetype } },
        { hl = mode_hl,                  strings = { location } },
      })
    end,
  },
})
require("oil").setup()

require("which-key").setup()
vim.keymap.set("n", "<leader>?", function()
  require("which-key").show({ global = false })
end, { desc = "Buffer Local Keymaps (which-key)" })

require("blink.cmp").setup({
  keymap = { preset = "default" },
  appearance = { nerd_font_variant = "mono" },
  completion = { documentation = { auto_show = false } },
  sources = { default = { "lsp", "path", "snippets", "buffer" } },
  fuzzy = { implementation = "lua" },
})

require("gitsigns").setup()

require("zk").setup({
  picker = "telescope",

  lsp = {
    -- `config` is passed to `vim.lsp.start(config)`
    config = {
      name = "zk",
      cmd = { "zk", "lsp" },
      filetypes = { "markdown" },
      -- on_attach = ...
      -- etc, see `:h vim.lsp.start()`
    },

    -- automatically attach buffers in a zk notebook that match the given filetypes
    auto_attach = {
      enabled = true,
    },
  },

  tags = {
    -- Configure how multiple tags should be combined in a ZkTags search
    -- Can be "AND" or "OR"
    multi_select_strategy = "AND",
  },
})

require("conform").setup({
  formatters_by_ft = {
    lua = { "stylua" },
    rust = { "rustfmt" },
    python = { "ruff_organize_imports", "ruff_format" },
    nix = { "nixfmt" },
    go = { "gofmt" },
    odin = { "odinfmt" },
    c = { "clang_format" },
    cpp = { "clang_format" },
    objc = { "clang_format" },
    objcpp = { "clang_format" },
    cuda = { "clang_format" },
    javascript = { "prettier" },
    javascriptreact = { "prettier" },
    typescript = { "prettier" },
    typescriptreact = { "prettier" },
    json = { "prettier" },
    jsonc = { "prettier" },
    yaml = { "prettier" },
    html = { "prettier" },
    css = { "prettier" },
    scss = { "prettier" },
    markdown = { "prettier" },
  },
})
