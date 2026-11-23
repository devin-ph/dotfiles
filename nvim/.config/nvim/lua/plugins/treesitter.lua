-- Syntax trees: highlighting, indentation and folds. nvim-treesitter's main branch only
-- installs parsers (it needs the tree-sitter CLI); Neovim itself starts highlighting per buffer.
-- Only the files Neovim edits: code goes to VSCodium (docs/adr/0005). html is here because
-- markdown injects it.
-- stylua: ignore
local parsers = {
  "bash", "css", "diff", "git_config", "git_rebase", "gitattributes", "gitcommit", "gitignore",
  "html", "hyprlang", "ini", "json", "json5", "lua", "luadoc", "luap", "markdown",
  "markdown_inline", "printf", "python", "regex", "toml", "vim", "vimdoc", "xml", "yaml", "zsh",
}

return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false, -- the main branch does not support lazy loading
    build = ":TSUpdate",
    config = function()
      local ts = require("nvim-treesitter")
      if vim.fn.executable("tree-sitter") == 1 then
        local installed = ts.get_installed()
        local missing = vim.tbl_filter(function(p) return not vim.tbl_contains(installed, p) end, parsers)
        if #missing > 0 then ts.install(missing) end
      else
        vim.notify(
          "tree-sitter CLI is missing: parsers cannot be built (pacman -S tree-sitter-cli)",
          vim.log.levels.WARN
        )
      end

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
        callback = function(ev)
          local lang = vim.treesitter.language.get_lang(ev.match)
          if not lang or not pcall(vim.treesitter.start, ev.buf, lang) then return end
          -- Indentation from the tree, except where the parser's indent queries are weak.
          if not vim.tbl_contains({ "markdown", "yaml", "python" }, ev.match) then
            vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },
}
