local bufnr, winid

--- Runners of the current buffer (notifies when there are none)
---@return table?
local function get_runners()
  local runners = vim.b.runners
  if not runners or vim.tbl_isempty(runners) then
    vim.notify('Runner not setup for this filetype', vim.log.levels.ERROR)
    return
  end
  return runners
end

local function toggle_playground()
  if winid and vim.api.nvim_win_is_valid(winid) then
    vim.api.nvim_win_hide(winid)
    vim.cmd('pclose')
    return
  end
  local runners = get_runners()
  if not runners then
    return
  end

  local ft = vim.bo.filetype
  local is_new = not bufnr or not vim.api.nvim_buf_is_valid(bufnr)
  bufnr = is_new and vim.api.nvim_create_buf(false, true) or bufnr
  winid = vim.api.nvim_open_win(bufnr, true, { split = 'right', win = 0, width = 100 })
  if is_new then
    vim.bo[bufnr].filetype = ft
    vim.wo[winid][0].statuscolumn = ''
    vim.wo[winid][0].winfixbuf = true
    vim.keymap.set('n', 'q', '<cmd>bd! | pclose<cr>', { buf = bufnr, desc = '[Q]uit' })
    vim.keymap.set({ 'n', 'x' }, '<CR>', ':RunCode<CR>', { buf = bufnr, desc = '[R]un Code' })
    if runners.prefix then
      vim.api.nvim_buf_set_lines(bufnr, 0, 0, false, { runners.prefix, '' })
    end
    vim.cmd.startinsert()
  end
end

---@param opts vim.api.keyset.create_user_command.command_args
local function run_code(opts)
  local runners = get_runners()
  if not runners then
    return
  end

  local version = opts.args ~= '' and opts.args or 'default'
  local cmd = version ~= 'prefix' and runners[version]
  if not cmd and version == 'default' then
    for key, runner in pairs(runners) do
      if key ~= 'prefix' then
        cmd = runner
        break
      end
    end
  end
  if not cmd then
    vim.notify("Runner '" .. version .. "' not found in vim.b.runners", vim.log.levels.ERROR)
    return
  end

  local lines = vim.api.nvim_buf_get_lines(0, opts.line1 - 1, opts.line2, false)
  if runners.prefix and lines[1] ~= runners.prefix then
    table.insert(lines, 1, runners.prefix)
  end

  local timeout = 1000
  local ok, proc = pcall(vim.system, { cmd }, { stdin = lines, text = true, timeout = timeout })
  if not ok then
    vim.notify(string.format("Failed to run '%s': %s", cmd, proc), vim.log.levels.ERROR)
    return
  end
  local result = proc:wait()

  local output_lines = vim.split(result.stdout or '', '\n', { trimempty = true })
  vim.list_extend(output_lines, vim.split(result.stderr or '', '\n', { trimempty = true }))
  -- vim.system sets code 124 when the timeout kills the process
  if result.code == 124 then
    table.insert(output_lines, string.format('[timed out after %dms]', timeout))
  elseif result.code ~= 0 then
    table.insert(output_lines, string.format('[exit code %d]', result.code))
  end

  vim.cmd('belowright pedit Code\\ Output | wincmd P')
  vim.cmd('setlocal buftype=nofile bufhidden=wipe nobuflisted noswapfile')
  vim.api.nvim_buf_set_lines(0, 0, -1, false, output_lines)
  vim.api.nvim_win_resize(0, -1, math.max(5, math.min(15, #output_lines)))
  vim.cmd.wincmd('p')
end

local function get_completions(arg_lead)
  return vim.tbl_filter(function(version)
    return version ~= 'default' and version ~= 'prefix' and vim.startswith(version, arg_lead)
  end, vim.tbl_keys(vim.b.runners or {}))
end

vim.api.nvim_create_user_command(
  'RunCode',
  run_code,
  { nargs = '?', range = '%', complete = get_completions, desc = 'Run code in current buffer or range' }
)

vim.keymap.set('n', '<leader>p', toggle_playground, { desc = '[P]layground' })
