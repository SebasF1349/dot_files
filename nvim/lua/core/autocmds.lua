local general = vim.api.nvim_create_augroup('General Settings', { clear = true })

-- filetype isn't set yet on BufReadPost, so wait for FileType to skip commit/rebase buffers
vim.api.nvim_create_autocmd('BufReadPost', {
  callback = function(ev)
    vim.api.nvim_create_autocmd('FileType', {
      buf = ev.buf,
      once = true,
      callback = function()
        local ft = vim.bo[ev.buf].filetype
        local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
        local valid = mark[1] > 1 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf)
        if valid and not vim.wo.diff and not ft:find('commit') and not ft:find('rebase') then
          vim.api.nvim_win_set_cursor(0, mark)
        end
      end,
      group = general,
    })
  end,
  group = general,
  desc = 'Open file at the last position it was edited earlier',
})

vim.api.nvim_create_autocmd({ 'TextYankPost', 'TextPutPost' }, {
  callback = function()
    vim.hl.hl_op()
  end,
  group = general,
  desc = 'Highlight on Yank and Put',
})

-- This is needed as the formatoptions are set in ft files in neovim core
vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev)
    if ev.match ~= 'markdown' and ev.match ~= 'gitcommit' then
      vim.opt_local.formatoptions:remove({ 'c', 'r', 'o' })
    end
  end,
  group = general,
  desc = "Don't auto comment after pressing enter in comment",
})

vim.api.nvim_create_autocmd({ 'BufWinEnter', 'WinEnter' }, {
  callback = function()
    local is_normal = vim.bo.buftype == '' and vim.bo.filetype ~= 'dbout'
    local id = vim.w.long_line_match

    if is_normal and not id then
      vim.w.long_line_match = vim.fn.matchadd('ColorColumn', '\\%101v', 100)
    elseif not is_normal and id then
      pcall(vim.fn.matchdelete, id)
      vim.w.long_line_match = nil
    end
  end,
  group = general,
  desc = 'Show when lines are longer than 100 chars',
})

vim.api.nvim_create_autocmd('BufWritePre', {
  callback = function(ev)
    if not ev.match:match('^%w%w+://') then
      vim.fs.mkdir(vim.fn.fnamemodify(ev.match, ':p:h'), { parents = true })
    end
  end,
  group = general,
  desc = 'Create dir when saving a file when an intermediate directory is missing.',
})

vim.api.nvim_create_autocmd({ 'WinEnter', 'WinLeave' }, {
  callback = function(ev)
    vim.wo.cursorline = ev.event == 'WinEnter'
  end,
  group = general,
  desc = 'Show cursorline only in the current window',
})

---@param ev vim.api.keyset.create_autocmd.callback_args
local function open_external_file(ev)
  local alt_buf = vim.fn.bufnr('#')
  local file = vim.fn.fnamemodify(ev.match, ':p')
  vim.ui.open(file)
  vim.notify('Opening file: ' .. file)

  if alt_buf ~= -1 and alt_buf ~= ev.buf and vim.fn.buflisted(alt_buf) == 1 then
    vim.api.nvim_set_current_buf(alt_buf)
  end
  vim.api.nvim_buf_delete(ev.buf, { force = true })
end

local exts = 'pdf,jpg,jpeg,webp,png,mp3,mp4,xls,xlsx,xopp,gif,doc,docx'
vim.api.nvim_create_autocmd('BufReadCmd', {
  pattern = string.format('*.{%s,%s}', exts, exts:upper()),
  group = vim.api.nvim_create_augroup('binFiles', { clear = true }),
  callback = open_external_file,
  desc = 'Open binary files with the default external program',
})
