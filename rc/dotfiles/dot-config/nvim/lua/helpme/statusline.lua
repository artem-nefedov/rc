-- Native statusline, replacing lualine.
--
-- Rendered via 'statusline' = "%!v:lua.require'helpme.statusline'.render()".
-- The "%!" expression runs in the context of the current window/buffer, and
-- its result may contain further %{}/%#Hl# items (see |'statusline'|). Because
-- "%!" always evaluates in the *current* window, we build per-window content
-- here and emit the inactive variant when g:statusline_winid is not current.

local M = {}

-- [[ Mode table ]]
-- Maps mode() values to a section name (used to pick the HelpmeStl<Name>A/B
-- highlight groups) and a display label. Keyed by the first char(s) of mode()
-- -- see |mode()|.
local mode_map = {
  ['n'] = { name = 'Normal', label = 'NORMAL' },
  ['no'] = { name = 'Normal', label = 'O-PENDING' },
  ['nov'] = { name = 'Normal', label = 'O-PENDING' },
  ['noV'] = { name = 'Normal', label = 'O-PENDING' },
  ['no\22'] = { name = 'Normal', label = 'O-PENDING' },
  ['niI'] = { name = 'Normal', label = 'NORMAL' },
  ['niR'] = { name = 'Normal', label = 'NORMAL' },
  ['niV'] = { name = 'Normal', label = 'NORMAL' },
  ['nt'] = { name = 'Normal', label = 'NORMAL' },
  ['ntT'] = { name = 'Normal', label = 'NORMAL' },
  ['v'] = { name = 'Visual', label = 'VISUAL' },
  ['vs'] = { name = 'Visual', label = 'VISUAL' },
  ['V'] = { name = 'Visual', label = 'V-LINE' },
  ['Vs'] = { name = 'Visual', label = 'V-LINE' },
  ['\22'] = { name = 'Visual', label = 'V-BLOCK' },
  ['\22s'] = { name = 'Visual', label = 'V-BLOCK' },
  ['s'] = { name = 'Visual', label = 'SELECT' },
  ['S'] = { name = 'Visual', label = 'S-LINE' },
  ['\19'] = { name = 'Visual', label = 'S-BLOCK' },
  ['i'] = { name = 'Insert', label = 'INSERT' },
  ['ic'] = { name = 'Insert', label = 'INSERT' },
  ['ix'] = { name = 'Insert', label = 'INSERT' },
  ['R'] = { name = 'Replace', label = 'REPLACE' },
  ['Rc'] = { name = 'Replace', label = 'REPLACE' },
  ['Rx'] = { name = 'Replace', label = 'REPLACE' },
  ['Rv'] = { name = 'Replace', label = 'V-REPLACE' },
  ['Rvc'] = { name = 'Replace', label = 'V-REPLACE' },
  ['Rvx'] = { name = 'Replace', label = 'V-REPLACE' },
  ['c'] = { name = 'Command', label = 'COMMAND' },
  ['cr'] = { name = 'Command', label = 'COMMAND' },
  ['cv'] = { name = 'Command', label = 'EX' },
  ['cvr'] = { name = 'Command', label = 'EX' },
  ['r'] = { name = 'Command', label = 'PROMPT' },
  ['rm'] = { name = 'Command', label = 'MORE' },
  ['r?'] = { name = 'Command', label = 'CONFIRM' },
  ['!'] = { name = 'Command', label = 'SHELL' },
  ['t'] = { name = 'Insert', label = 'TERMINAL' },
}

-- [[ Highlight groups ]]
-- Colors come straight from kanagawa's palette, matching the theme lualine
-- used (kanagawa.nvim/lua/lualine/themes/kanagawa.lua). Rebuilt on ColorScheme
-- so a :KanagawaCompile / theme-variant change stays in sync.
local function setup_highlights()
  local t = require('kanagawa.colors').setup().theme

  -- Per-mode accents (section a bg / section b fg), matching kanagawa's
  -- lualine theme. Section a fg is bg_m3 for normal, bg for other modes;
  -- section b bg is diff.change for normal, ui.bg otherwise.
  local modes = {
    Normal  = { accent = t.syn.fun,      a_fg = t.ui.bg_m3, b_bg = t.diff.change },
    Insert  = { accent = t.diag.ok,      a_fg = t.ui.bg,    b_bg = t.ui.bg },
    Visual  = { accent = t.syn.keyword,  a_fg = t.ui.bg,    b_bg = t.ui.bg },
    Replace = { accent = t.syn.constant, a_fg = t.ui.bg,    b_bg = t.ui.bg },
    Command = { accent = t.syn.operator, a_fg = t.ui.bg,    b_bg = t.ui.bg },
  }

  for name, m in pairs(modes) do
    vim.api.nvim_set_hl(0, 'HelpmeStl' .. name .. 'A', { fg = m.a_fg, bg = m.accent, bold = true })
    vim.api.nvim_set_hl(0, 'HelpmeStl' .. name .. 'B', { fg = m.accent, bg = m.b_bg })
  end

  -- Plain section ("c").
  vim.api.nvim_set_hl(0, 'HelpmeStlC', { fg = t.ui.fg, bg = t.ui.bg_p1 })

  -- Diff (gitsigns) colors on the section-b background.
  vim.api.nvim_set_hl(0, 'HelpmeStlDiffAdd', { fg = t.vcs.added, bg = t.ui.bg })
  vim.api.nvim_set_hl(0, 'HelpmeStlDiffChange', { fg = t.vcs.changed, bg = t.ui.bg })
  vim.api.nvim_set_hl(0, 'HelpmeStlDiffDelete', { fg = t.vcs.removed, bg = t.ui.bg })

  -- Whitespace warning: orange background (matches old lualine config).
  vim.api.nvim_set_hl(0, 'HelpmeStlWarn', { fg = t.ui.bg, bg = t.diag.warning, bold = true })

  -- Inactive window sections, matching kanagawa's lualine `inactive` theme.
  vim.api.nvim_set_hl(0, 'HelpmeStlInactive', { fg = t.ui.fg_dim, bg = t.ui.bg_m3 })
end

M.setup_highlights = setup_highlights

-- [[ Component builders ]]

-- Component separator, matching the old lualine `component_separators = '|'`.
-- lualine draws the separator in the *section's own* highlight (not a special
-- color), so join() takes the section highlight to paint the "|" with.
local function join(parts, hl)
  local out = {}
  for _, p in ipairs(parts) do
    if p ~= nil and p ~= '' then
      out[#out + 1] = p
    end
  end
  local sep = ' ' .. (hl or '') .. '|' .. ' '
  return table.concat(out, sep)
end

-- Escape "%" so user-derived text (branch names, paths, filetypes, ...) is not
-- interpreted as statusline format items. Mirrors lualine's utils.stl_escape;
-- a branch like "feat/100%done" would otherwise have "%d" expanded.
local function stl_escape(s)
  return (tostring(s):gsub('%%', '%%%%'))
end

local function current_mode()
  local m = vim.api.nvim_get_mode().mode
  return mode_map[m] or mode_map[m:sub(1, 1)] or { name = 'Normal', label = m:upper() }
end

-- Center `s` within a field of at least `width` columns (extra column goes on
-- the right). Strings longer than `width` are returned unchanged.
local function center(s, width)
  local pad = width - #s
  if pad <= 0 then
    return s
  end
  local left = math.floor(pad / 2)
  return string.rep(' ', left) .. s .. string.rep(' ', pad - left)
end

-- git branch from gitsigns (section "b")
local function git_branch()
  local head = vim.b.gitsigns_head
  if head == nil or head == '' then
    return ''
  end
  head = stl_escape(head)
  return " " .. head
end

-- git diff counts from gitsigns (section "b")
local function git_diff()
  local d = vim.b.gitsigns_status_dict
  if not d then
    return ''
  end
  local parts = {}
  if (d.added or 0) > 0 then
    parts[#parts + 1] = '%#HelpmeStlDiffAdd#+' .. d.added
  end
  if (d.changed or 0) > 0 then
    parts[#parts + 1] = '%#HelpmeStlDiffChange#~' .. d.changed
  end
  if (d.removed or 0) > 0 then
    parts[#parts + 1] = '%#HelpmeStlDiffDelete#-' .. d.removed
  end
  if #parts == 0 then
    return ''
  end
  return table.concat(parts, ' ')
end

-- mixed-indent / trailing-whitespace detection (cached per buffer).
-- Caching mirrors the old lualine setup; see the autocmd in setup().
local function whitespace_detect()
  if vim.bo.buftype ~= '' then
    return ''
  end
  if vim.b.helpme_ws_cache == nil then
    local mix_indent
    if vim.o.expandtab then
      mix_indent = vim.fn.search([[\v^(\t| +\t)]], 'nwc')
    else
      mix_indent = vim.fn.search([[\v^( |\t+ )]], 'nwc')
    end
    local tr_space = vim.fn.search([[\s$]], 'nwc')
    vim.b.helpme_ws_cache = (mix_indent ~= 0 and 'MI:' .. mix_indent or '')
      .. (tr_space ~= 0 and 'TW:' .. tr_space or '')
  end
  return vim.b.helpme_ws_cache
end

-- progress through the file, matching lualine's `progress` component.
local function progress()
  local cur = vim.fn.line('.')
  local total = vim.fn.line('$')
  if cur == 1 then
    return 'Top'
  elseif cur == total then
    return 'Bot'
  end
  return string.format('%d%%%%', math.floor(cur / total * 100))
end

-- cursor location, matching lualine's `location` component: line right-padded
-- to 3, column (character-based, like lualine) left-padded to 2.
local function location()
  return string.format('%3d:%-2d', vim.fn.line('.'), vim.fn.charcol('.'))
end

-- [[ Special buffer renderers (former lualine extensions) ]]

local function render_terminal(hl, label)
  -- In a terminal buffer the mode label is usually "TERMINAL" (mode t) or
  -- "NORMAL" (mode nt), which differ in width and would shift the whole line.
  -- Center within the width of "TERMINAL" so those common modes stay aligned.
  -- This is a minimum width only: a longer label (e.g. a visual/operator-
  -- pending mode reached from terminal-normal) still expands and shifts.
  label = center(label, #'TERMINAL')
  local b = {}
  if vim.b.terminal_git_branch and vim.b.terminal_git_branch ~= '' then
    b[#b + 1] = hl.b .. " " .. stl_escape(vim.b.terminal_git_branch)
  end
  if vim.b.terminal_kube_ctx and vim.b.terminal_kube_ctx ~= '' then
    b[#b + 1] = hl.b .. '󱃾 ' .. stl_escape(vim.b.terminal_kube_ctx)
  end
  if vim.b.terminal_aws_profile and vim.b.terminal_aws_profile ~= '' then
    b[#b + 1] = hl.b .. " " .. stl_escape(vim.b.terminal_aws_profile)
  end
  if vim.b.terminal_gh_profile and vim.b.terminal_gh_profile ~= '' then
    b[#b + 1] = hl.b .. " " .. stl_escape(vim.b.terminal_gh_profile)
  end
  local section_b = #b > 0 and (hl.b .. ' ' .. join(b, hl.b) .. ' ') or ''
  local cwd = stl_escape(vim.fn.fnamemodify(vim.b.terminal_pwd or vim.fn.getcwd(), ':~:.'))
  -- "%<" marks where Neovim truncates when the line doesn't fit. lualine puts
  -- it before the first section past "b", so section a (mode) and section b
  -- (branch/kube/aws/gh) stay intact and the cwd shortens from the left.
  -- Location is lualine's section z, which maps to the section-"a" highlight.
  return table.concat({
    hl.a .. ' ' .. label .. ' ',
    section_b,
    '%<',
    hl.c .. ' ' .. cwd,
    '%=',
    hl.a .. ' ' .. location() .. ' ',
  })
end

local function render_oil(hl, label)
  local dir = stl_escape(require('oil').get_current_dir() or '')
  return table.concat({
    hl.a .. ' ' .. label .. ' ',
    hl.b .. ' ' .. dir .. ' ',
    '%<',
    '%=',
    hl.a .. ' oil ',
  })
end

local function render_trouble(hl, label)
  local text = ''
  local opts = require('trouble.config').options
  if opts and opts.mode then
    local words = vim.split(opts.mode, '[%W]')
    for i, word in ipairs(words) do
      words[i] = word:sub(1, 1):upper() .. word:sub(2)
    end
    text = table.concat(words, ' ')
  end
  text = stl_escape(text)
  return table.concat({
    hl.a .. ' ' .. label .. ' ',
    hl.b .. ' ' .. text .. ' ',
    '%<',
    hl.c,
    '%=',
    hl.c .. ' ' .. stl_escape(vim.bo.filetype) .. ' ',
    hl.b .. ' ' .. progress() .. ' ',
    hl.a .. ' ' .. location() .. ' ',
  })
end

local function render_fugitive(hl, _label)
  -- Mirrors lualine's builtin fugitive extension: section a is the fugitive
  -- branch (icon + FugitiveHead, no mode label), the middle is empty, and
  -- section z is the location. See lualine/extensions/fugitive.lua.
  local head = stl_escape(vim.fn.FugitiveHead())
  return table.concat({
    hl.a .. "  " .. head .. " ",
    '%<',
    hl.c,
    '%=',
    hl.a .. ' ' .. location() .. ' ',
  })
end

local function render_dapui(hl, _label)
  -- Mirrors lualine's builtin nvim-dap-ui extension: the only section is a,
  -- holding the filename (tail, no modified/readonly flags). Everything else
  -- is the empty section-c divider. See lualine/extensions/nvim-dap-ui.lua
  -- (lualine_a = { { 'filename', file_status = false } }).
  local name = stl_escape(vim.fn.expand('%:t'))
  if name == '' then
    name = '[No Name]'
  end
  return table.concat({
    hl.a .. ' ' .. name .. ' ',
    hl.c .. '%=',
  })
end

-- Map special filetypes/buftypes to a dedicated renderer.
local function special_renderer()
  local ft = vim.bo.filetype
  if vim.bo.buftype == 'terminal' then
    return render_terminal
  elseif ft == 'oil' then
    return render_oil
  elseif ft == 'Trouble' then
    return render_trouble
  elseif ft == 'fugitive' then
    return render_fugitive
  elseif ft == 'dapui_scopes' or ft == 'dapui_breakpoints'
      or ft == 'dapui_stacks' or ft == 'dapui_watches'
      or ft == 'dapui_console' or ft == 'dap-repl' then
    return render_dapui
  end
  return nil
end

-- [[ Default statusline ]]

local function render_default(hl, label)
  -- section b: branch | diff
  local b = {}
  local branch = git_branch()
  if branch ~= '' then
    b[#b + 1] = hl.b .. branch
  end
  local diff = git_diff()
  if diff ~= '' then
    b[#b + 1] = diff
  end
  local section_b = #b > 0 and (hl.b .. ' ' .. join(b, hl.b) .. ' ') or ''

  -- Right-side sections. lualine maps section highlights x->c, y->b, z->a,
  -- so: x (encoding/fileformat/filetype) uses c, y (progress) uses b,
  -- z (location + whitespace warning) uses a.
  local x = { vim.bo.fileencoding, vim.bo.fileformat, vim.bo.filetype }
  local section_x = {}
  for _, v in ipairs(x) do
    if v ~= nil and v ~= '' then
      section_x[#section_x + 1] = stl_escape(v)
    end
  end
  section_x = #section_x > 0 and (hl.c .. ' ' .. join(section_x, hl.c) .. ' ') or ''

  -- section z: location, then the whitespace warning. lualine strips the
  -- component separator before a color-overridden component, so there is no
  -- "|" between location and the orange whitespace flag.
  local section_z = hl.a .. ' ' .. location() .. ' '
  local ws = whitespace_detect()
  if ws ~= '' then
    section_z = section_z .. '%#HelpmeStlWarn# ' .. ws .. ' '
  end

  return table.concat({
    hl.a .. ' ' .. label .. ' ',
    section_b,
    '%<',
    hl.c .. ' %f %m%r%h%w',
    '%=',
    section_x,
    hl.b .. ' ' .. progress() .. ' ',
    section_z,
  })
end

-- Entry point referenced by 'statusline'. The "%!" expression always runs in
-- the *current* window's context, but a statusline is drawn for every window.
-- We read the owning window from g:statusline_winid and evaluate all buffer-
-- dependent logic inside nvim_win_call so each window renders from its own
-- buffer -- matching how lualine computes a per-window string.
function M.render()
  local win = tonumber(vim.g.statusline_winid) or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then
    return ''
  end

  local active = win == vim.api.nvim_get_current_win()

  return vim.api.nvim_win_call(win, function()
    local mode = current_mode()
    -- Active windows get mode-colored sections; inactive windows get all
    -- sections dimmed, matching lualine's inactive theme.
    local hl
    if active then
      hl = {
        a = '%#HelpmeStl' .. mode.name .. 'A#',
        b = '%#HelpmeStl' .. mode.name .. 'B#',
        c = '%#HelpmeStlC#',
      }
    else
      local dim = '%#HelpmeStlInactive#'
      hl = { a = dim, b = dim, c = dim }
    end

    -- Special buffers (terminal, oil, trouble, ...) keep their full layout
    -- both active and inactive; only the highlight changes -- like lualine
    -- reusing an extension's sections for inactive windows.
    local special = special_renderer()
    if special then
      return special(hl, mode.label)
    end

    -- Plain buffers: full layout when active, reduced (filename + location)
    -- when inactive, mirroring lualine's inactive_sections. "%<" truncates the
    -- filename (section c) rather than the location.
    if not active then
      return hl.c .. ' %<%f %m%r%h%w%=' .. location() .. ' '
    end
    return render_default(hl, mode.label)
  end)
end

-- [[ Setup ]]

function M.setup()
  setup_highlights()

  -- the mode indicator lives in the statusline now
  vim.o.showmode = false
  vim.o.statusline = "%!v:lua.require'helpme.statusline'.render()"

  local group = vim.api.nvim_create_augroup('helpme_statusline', { clear = true })

  -- rebuild highlights when the colorscheme / background changes
  vim.api.nvim_create_autocmd({ 'ColorScheme', 'OptionSet' }, {
    group = group,
    callback = function(ev)
      if ev.event == 'OptionSet' and ev.match ~= 'background' then
        return
      end
      setup_highlights()
    end,
  })

  -- Invalidate the whitespace cache, then force a redraw so idle updates
  -- (e.g. trailing-whitespace detection) appear without further user action.
  -- CursorHold fires after 'updatetime' of inactivity, giving lualine's
  -- idle-refresh behavior without a constant polling timer.
  vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI', 'BufWritePost' }, {
    group = group,
    pattern = '*',
    callback = function()
      vim.b.helpme_ws_cache = nil
      -- whitespace is per-buffer and shown only in the focused window, so the
      -- current window's statusline is all that needs refreshing here.
      vim.cmd.redrawstatus()
    end,
  })

  -- Most statusline-relevant events (WinEnter, BufEnter, FileType, VimResized,
  -- CursorMoved, ModeChanged) already mark the statusline dirty, and because
  -- our 'statusline' is a "%!" expression, Neovim re-evaluates it on its next
  -- scheduled redraw -- so we don't force anything for those. Forcing an
  -- immediate redrawstatus! during those events (as a lualine-style refresh)
  -- repaints mid-command and shows transient buffer state (e.g. the flash of
  -- the old buffer while :Git builds the fugitive window).
  --
  -- Only events that fire while Neovim is otherwise idle -- so no redraw is
  -- scheduled on its own -- need a manual nudge. Those update the current
  -- buffer's content (branch/diff, session state), so a plain redrawstatus
  -- (current window only, no bang) is enough and avoids the all-window,
  -- eager repaint the bang forces.
  vim.api.nvim_create_autocmd({ 'SessionLoadPost', 'FileChangedShellPost' }, {
    group = group,
    pattern = '*',
    command = 'redrawstatus',
  })

  -- gitsigns updates its status dict asynchronously; redraw when it signals
  -- so branch/diff refresh without waiting for the next user action. This
  -- fires while idle (no scheduled redraw) and only affects the focused
  -- buffer's branch/diff, so a plain current-window redraw is enough.
  vim.api.nvim_create_autocmd('User', {
    group = group,
    pattern = 'GitSignsUpdate',
    command = 'redrawstatus',
  })
end

return M
