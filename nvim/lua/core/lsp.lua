vim.env.PATH = vim.fn.stdpath('data') .. '/mason/bin' .. (vim.fn.has('win32') ~= 0 and ';' or ':') .. vim.env.PATH

local M = {}

vim.api.nvim_create_autocmd('LspProgress', {
  callback = function(ev)
    local value, client_id = ev.data.params.value, ev.data.client_id
    local client = assert(vim.lsp.get_clients({ id = client_id })[1])
    vim.api.nvim_echo({ { value.message or 'finished' } }, false, {
      id = 'lsp.' .. ev.data.params.token,
      kind = 'progress',
      source = 'lsp',
      status = value.kind == 'end' and 'success' or 'running',
      title = ('[%s] %s'):format(client.name or client_id, value.title),
      percent = value.percentage,
    })
  end,
})

vim.diagnostic.config({
  underline = false,
  float = {
    severity_sort = true,
    header = '',
    prefix = '',
    format = function(d)
      return '- ' .. d.message
    end,
    suffix = function(d)
      return d.code and ('[%s: %s]'):format(d.source, d.code) or ('[%s]'):format(d.source), ''
    end,
  },
  jump = {
    on_jump = function(diagnostic, bufnr)
      if diagnostic then
        vim.diagnostic.open_float({ bufnr = bufnr, scope = 'cursor', focus = false, header = 'Cursor Diagnostics:' })
      end
    end,
  },
  severity_sort = true,
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = '',
      [vim.diagnostic.severity.WARN] = '',
      [vim.diagnostic.severity.INFO] = '',
      [vim.diagnostic.severity.HINT] = '',
    },
    numhl = {
      [vim.diagnostic.severity.ERROR] = 'DiagnosticSignError',
      [vim.diagnostic.severity.WARN] = 'DiagnosticSignWarn',
      [vim.diagnostic.severity.INFO] = 'DiagnosticSignInfo',
      [vim.diagnostic.severity.HINT] = 'DiagnosticSignHint',
    },
  },
})

vim.lsp.codelens.enable(true)
vim.lsp.linked_editing_range.enable(true)

vim.o.pumheight = 6
vim.o.completeopt = 'menuone,popup,noselect,fuzzy'
vim.o.completeitemalign = 'kind,abbr,menu'

vim.keymap.set('i', '<C-n>', function()
  if vim.fn.pumvisible() ~= 0 then
    vim.api.nvim_feedkeys(vim.keycode('<C-n>'), 'n', false)
  elseif next(vim.lsp.get_clients({ bufnr = 0, method = 'textDocument/completion' })) then
    vim.lsp.completion.get()
  elseif vim.bo.omnifunc == '' then
    vim.api.nvim_input('<C-x><C-n>')
  else
    vim.api.nvim_input('<C-x><C-o>')
  end
end, { desc = 'Trigger And Select Next Completion' })

vim.keymap.set('s', '<BS>', '<C-O>s', { desc = 'Delete Selected Text' })

--- Call `callback` with the references (of the symbol under the cursor) that are in the current file
---@param callback fun(items: vim.quickfix.entry[], buf: integer)
local function local_references(callback)
  local buf = vim.api.nvim_get_current_buf()
  local name = vim.api.nvim_buf_get_name(buf)
  vim.lsp.buf.references(nil, {
    on_list = function(options)
      local items = vim.tbl_filter(function(item)
        return item.bufnr == buf or item.filename == name
      end, options and options.items or {})
      if #items == 0 then
        vim.notify('No references found in the current file', vim.log.levels.WARN)
        return
      end
      callback(items, buf)
    end,
  })
end

local function jump_to_reference(direction)
  return function()
    local_references(function(items)
      local lnum, col = vim.fn.line('.'), vim.fn.col('.')
      local next_location = 1
      for i, item in ipairs(items) do
        if item.lnum == lnum and col >= item.col and col <= item.end_col then
          next_location = i + direction
          break
        end
      end
      local target = items[(next_location - 1) % #items + 1] -- wrap around
      vim.api.nvim_win_set_cursor(0, { target.lnum, target.col - 1 })
    end)
  end
end

vim.keymap.set('n', '[r', jump_to_reference(-1), { desc = 'Jump to previous [R]eference' })
vim.keymap.set('n', ']r', jump_to_reference(1), { desc = 'Jump to next [R]eference' })

local ns_hl = vim.api.nvim_create_namespace('hlreferences')
vim.keymap.set('n', '<leader>8', function()
  local_references(function(items, buf)
    local ids = vim.tbl_map(function(item)
      return vim.api.nvim_buf_set_extmark(buf, ns_hl, item.lnum - 1, item.col - 1, {
        hl_group = 'LspReferenceText',
        end_col = item.end_col - 1,
      })
    end, items)
    vim.defer_fn(function()
      if vim.api.nvim_buf_is_valid(buf) then
        for _, id in ipairs(ids) do
          vim.api.nvim_buf_del_extmark(buf, ns_hl, id)
        end
      end
    end, 10 * 1000)
  end)
end, { desc = 'LSP: Highlight all references' })

vim.keymap.set('n', ']e', function()
  vim.diagnostic.jump({ count = vim.v.count1, severity = vim.diagnostic.severity.ERROR })
end, { desc = 'Go to next [E]rror message' })
vim.keymap.set('n', '[e', function()
  vim.diagnostic.jump({ count = -vim.v.count1, severity = vim.diagnostic.severity.ERROR })
end, { desc = 'Go to prev [E]rror message' })

vim.keymap.set('n', '<C-w>d', function()
  if
    vim.diagnostic.open_float({ scope = 'c', header = 'Cursor Diagnostics:' })
    or vim.diagnostic.open_float({ scope = 'l', header = 'Line Diagnostics:' })
  then
    return
  end
  vim.notify('No diagnostics found', vim.log.levels.INFO)
end, { desc = 'Floating Diagnostics' })

vim.keymap.set('n', 'gr', '<NOP>', { desc = 'LSP mappings' })

vim.keymap.set('n', 'gro', function()
  if vim.fn.exists(':OrganizeImports') > 0 then
    vim.cmd('OrganizeImports')
  else
    vim.lsp.buf.code_action({ context = { only = { 'source.organizeImports' } }, apply = true })
  end
end, { desc = 'LSP: [O]rganize Imports' })

for _, key in ipairs({ '<C-u>', '<C-d>' }) do
  vim.keymap.set({ 'n', 'i' }, key, function()
    local win = vim.b.lsp_floating_preview
    local lines = win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))
    local height = lines and vim.api.nvim_win_get_height(win)
    if not lines or height >= lines then
      vim.api.nvim_feedkeys(vim.keycode(key), 'n', true)
      return
    end
    local row, col = unpack(vim.api.nvim_win_get_cursor(win))
    row = key == '<C-u>' and math.max(row - height + 1, 1) or math.min(row + height - 1, lines)
    vim.api.nvim_win_set_cursor(win, { row, col })
  end, { desc = 'Scroll Docs' })
end

for _, name in ipairs({ 'hover', 'signature_help' }) do
  local original = vim.lsp.buf[name]
  vim.lsp.buf[name] = function()
    original({
      anchor_bias = 'above',
      max_height = vim.fn.screenrow() == vim.o.scrolloff + 1 and vim.o.scrolloff - 1 or 8,
      max_width = math.floor(vim.o.columns * 0.4),
    })
  end
end

local Kind = vim.lsp.protocol.CompletionItemKind
local completion_kinds = {
  Class = '󰠱',
  Color = '󰏘',
  Constant = '󰏿',
  Constructor = '',
  Enum = '',
  EnumMember = '',
  Event = '',
  Field = '󰜢',
  File = '󰈙',
  Folder = '󰉋',
  Function = '󰊕',
  Interface = '',
  Keyword = '󰌋',
  Method = '󰆧',
  Module = '',
  Operator = '󰆕',
  Property = '󰜢',
  Reference = '󰈇',
  Snippet = '',
  Struct = '󰙅',
  Text = '󰉿',
  TypeParameter = '',
  Unit = '󰑭',
  Value = '󰎠',
  Variable = '󰀫',
}

-- copied from https://github.com/neovim/nvim-lspconfig/blob/2163c54bb6cfec53e3e555665ada945b8c8331b9/lua/lspconfig/util.lua#L393-L398
-- until https://github.com/neovim/neovim/issues/33225 gets resolved
local function bufname_valid(bufname)
  return bufname:match('^/')
    or bufname:match('^[a-zA-Z]:')
    or bufname:match('^zipfile://')
    or bufname:match('^tarfile:')
end

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('lsp-attach', { clear = true }),
  callback = function(args)
    local client_id, buf = args.data.client_id, args.buf
    local bufname = vim.api.nvim_buf_get_name(buf)
    if #bufname ~= 0 and not bufname_valid(bufname) then
      return
    end

    vim.lsp.completion.enable(true, client_id, buf, {
      autotrigger = true,
      convert = function(item)
        local label = item.label
        if vim.o.filetype == 'php' then
          label = label:gsub('%s*%b[]', '')
        end
        local kind = Kind[item.kind]
        local detail = item.labelDetails and item.labelDetails.detail or item.detail
        if detail and #detail > 40 then
          detail = detail:sub(1, 40) .. '…'
        end
        return {
          abbr = label,
          menu = detail,
          kind = completion_kinds[kind],
          kind_hlgroup = kind and 'CmpItemKind' .. kind or 'CmpItemKindUnit',
        }
      end,
    })

    local client = assert(vim.lsp.get_client_by_id(client_id))
    if client:supports_method('workspace/diagnostic', buf) then
      vim.lsp.buf.workspace_diagnostics({ client_id = client_id })
    else
      local ok_wd, wd = pcall(require, 'workspace-diagnostics')
      if ok_wd then
        wd.populate_workspace_diagnostics(client, buf)
      end
    end
  end,
})

M.servers = {}
for _, v in ipairs(vim.api.nvim_get_runtime_file('lsp/*', true)) do
  M.servers[vim.fn.fnamemodify(v, ':t:r')] = true
end

vim.lsp.enable(vim.tbl_keys(M.servers))

vim.lsp.commands['editor.action.triggerParameterHints'] = vim.lsp.buf.signature_help
vim.lsp.commands['editor.action.triggerSuggest'] = vim.lsp.completion.get

return M
