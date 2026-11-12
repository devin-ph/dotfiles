local api = vim.api
local function augroup(name) return api.nvim_create_augroup("User" .. name, { clear = true }) end
local autocmd = api.nvim_create_autocmd

-- A yanked region glows briefly.
autocmd("TextYankPost", {
  group = augroup("YankGlow"),
  callback = function() vim.hl.on_yank({ higroup = "IncSearch", timeout = 180 }) end,
})

-- Relative numbers while moving, absolute while typing (only where numbers are shown).
autocmd({ "InsertEnter", "InsertLeave" }, {
  group = augroup("NumberMode"),
  callback = function(ev)
    if vim.wo.number then vim.wo.relativenumber = ev.event == "InsertLeave" end
  end,
})

-- Prose: soft wrap at words, spelling, and no numbers, for an uncluttered page.
-- (The sign column stays as a left margin.)
autocmd("FileType", {
  group = augroup("Prose"),
  pattern = { "markdown", "text", "gitcommit", "typst", "tex", "rst", "asciidoc", "org" },
  callback = function()
    local wo = vim.wo[0][0]
    wo.wrap, wo.number, wo.relativenumber = true, false, false
    wo.spell = true
    wo.list = false
  end,
})

-- Vietnamese input: leaving insert mode switches fcitx5 to direct input, so j/k/w are
-- motions again; entering insert mode restores it if it was on. Asynchronous, no lag.
if vim.fn.executable("fcitx5-remote") == 1 then
  local restore = false
  local group = augroup("Fcitx")
  autocmd("InsertLeave", {
    group = group,
    callback = function()
      vim.system({ "fcitx5-remote" }, { text = true }, function(r)
        restore = vim.trim(r.stdout or "") == "2"
        if restore then vim.system({ "fcitx5-remote", "-c" }) end
      end)
    end,
  })
  autocmd("InsertEnter", {
    group = group,
    callback = function()
      if restore then vim.system({ "fcitx5-remote", "-o" }) end
    end,
  })
end

-- Binary files open in their desktop application (xdg-open), not as a garbled buffer.
-- Images still show inline inside markdown and in picker previews (snacks.image).
local binary = {
  "pdf",
  "png",
  "jpg",
  "jpeg",
  "gif",
  "webp",
  "avif",
  "bmp",
  "ico",
  "tiff",
  "heic",
  "mp4",
  "mkv",
  "webm",
  "mov",
  "avi",
  "mp3",
  "flac",
  "ogg",
  "wav",
  "m4a",
  "doc",
  "docx",
  "xls",
  "xlsx",
  "ppt",
  "pptx",
  "odt",
  "ods",
  "odp",
  "zip",
  "7z",
  "rar",
  "tar",
  "gz",
  "xz",
  "zst",
  "woff",
  "woff2",
  "ttf",
  "otf",
}
autocmd("BufReadCmd", {
  group = augroup("OpenExternally"),
  pattern = vim.tbl_map(function(ext) return "*." .. ext end, binary),
  callback = function(ev)
    vim.ui.open(ev.match)
    vim.notify("Opened externally: " .. vim.fn.fnamemodify(ev.match, ":t"), vim.log.levels.INFO)
    vim.schedule(function()
      if not api.nvim_buf_is_valid(ev.buf) then return end
      -- Go back to where we were; a lone buffer is replaced by an empty one.
      local alt = vim.fn.bufnr("#")
      for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
        api.nvim_win_call(win, function()
          if alt > 0 and alt ~= ev.buf and api.nvim_buf_is_valid(alt) then
            vim.cmd.buffer(alt)
          else
            vim.cmd.enew()
          end
        end)
      end
      pcall(api.nvim_buf_delete, ev.buf, { force = true })
    end)
  end,
})

-- Reopening a file puts the cursor where it was left.
autocmd("BufReadPost", {
  group = augroup("LastPlace"),
  callback = function(ev)
    if vim.tbl_contains({ "gitcommit", "gitrebase" }, vim.bo[ev.buf].filetype) then return end
    local mark = api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= api.nvim_buf_line_count(ev.buf) then pcall(api.nvim_win_set_cursor, 0, mark) end
  end,
})

-- Files changed outside reload when focus returns.
autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
  group = augroup("Checktime"),
  callback = function()
    if vim.o.buftype ~= "nofile" then vim.cmd.checktime() end
  end,
})

-- Transient windows close with q.
autocmd("FileType", {
  group = augroup("CloseWithQ"),
  pattern = { "help", "qf", "checkhealth", "man", "startuptime" },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, silent = true, desc = "Close" })
  end,
})

-- Writing to a new path creates its directories.
autocmd("BufWritePre", {
  group = augroup("MakeDirs"),
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then return end -- scp://, ...
    vim.fn.mkdir(vim.fn.fnamemodify(vim.uv.fs_realpath(ev.match) or ev.match, ":p:h"), "p")
  end,
})

-- Can this user write the path (or create it: the nearest existing directory is writable)?
local function writable(path)
  if vim.uv.fs_stat(path) then return vim.fn.filewritable(path) == 1 end
  local dir = vim.fn.fnamemodify(path, ":h")
  while dir ~= "/" and not vim.uv.fs_stat(dir) do
    dir = vim.fn.fnamemodify(dir, ":h")
  end
  return vim.fn.filewritable(dir) == 2
end
local function is_url(path) return path:match("^%w%w+:[\\/][\\/]") ~= nil end

-- Files owned by root (/etc/...): :w asks for the sudo password once and writes through
-- `sudo tee`, so there is no need to reopen them with sudoedit.
local function sudo_write(buf, path)
  local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
  local content = table.concat(lines, "\n") .. ((vim.bo[buf].eol or vim.bo[buf].fixeol) and "\n" or "")
  local stdin
  if vim.system({ "sudo", "-n", "true" }):wait().code == 0 then
    stdin = content
  else
    local ok, pw = pcall(vim.fn.inputsecret, "[sudo] password: ")
    if not ok or pw == "" then return vim.notify("Not written", vim.log.levels.WARN) end
    stdin = pw .. "\n" .. content
  end
  local r = vim.system({ "sudo", "-S", "-p", "", "tee", "--", path }, { stdin = stdin }):wait()
  if r.code ~= 0 then
    local err = vim.trim(r.stderr or "")
    return vim.notify("sudo write failed" .. (err ~= "" and (": " .. err) or ""), vim.log.levels.ERROR)
  end
  if path ~= vim.fn.fnamemodify(api.nvim_buf_get_name(buf), ":p") then return end -- :w to another file
  vim.bo[buf].modified = false
  vim.cmd.checktime() -- the file on disk is newer now; take it in quietly (autoread)
  vim.notify("Written as root: " .. vim.fn.fnamemodify(path, ":~"), vim.log.levels.INFO)
end
autocmd({ "BufReadPost", "BufNewFile" }, {
  group = augroup("SudoWrite"),
  callback = function(ev)
    local path = api.nvim_buf_get_name(ev.buf)
    if path == "" or is_url(path) or vim.bo[ev.buf].buftype ~= "" or writable(path) then return end
    if vim.fn.executable("sudo") == 0 then return end
    vim.b[ev.buf].sudo_write = true
    vim.bo[ev.buf].readonly = false -- otherwise :w stops at "readonly" before reaching sudo
    autocmd("BufWriteCmd", {
      group = augroup("SudoWrite" .. ev.buf),
      buffer = ev.buf,
      callback = function(w)
        local target = vim.fn.fnamemodify(w.match, ":p")
        if writable(target) then -- :w to some other, ordinary path
          vim.cmd.write({ target, bang = true, mods = { noautocmd = true } })
        else
          sudo_write(w.buf, target)
        end
      end,
    })
  end,
})
