local function apply_case(match, replacement)
  local lower_match = match:lower()
  local upper_match = match:upper()
  if match == upper_match and match ~= lower_match then
    return replacement:upper()
  end
  if match == lower_match then
    return replacement:lower()
  end
  local title_match = lower_match:sub(1, 1):upper() .. lower_match:sub(2)
  if match == title_match then
    local lower_replacement = replacement:lower()
    return lower_replacement:sub(1, 1):upper() .. lower_replacement:sub(2)
  end
  return replacement
end

return {
  'MagicDuck/grug-far.nvim',
  cmd = 'GrugFar',
  keys = {
    {
      '<leader>br',
      function()
        local path = vim.fn.expand '%'
        if path == '' then
          vim.notify('grug-far: current buffer has no file', vim.log.levels.WARN)
          return
        end
        require('grug-far').open {
          transient = true,
          prefills = {
            paths = vim.fn.fnameescape(path),
            flags = '-i',
          },
        }
      end,
      desc = '[R]eplace in current buffer (case-preserving, with preview)',
    },
  },
  opts = {
    enabledReplacementInterpreters = { 'case-preserving' },
    replacementInterpreter = 'case-preserving',
    engines = {
      ripgrep = {
        placeholders = {
          ['replacement_case-preserving'] = 'replacement text (preserves lower/Title/UPPER case)',
        },
      },
    },
  },
  config = function(_, opts)
    local replacementInterpreter = require 'grug-far.replacementInterpreter'
    local originalGet = replacementInterpreter.getReplacementInterpreter
    local originalSet = replacementInterpreter.setReplacementInterpreter
    local case_preserving = {
      type = 'case-preserving',
      language = 'text',
      get_eval_fn = function(replacement)
        return function(match)
          return apply_case(match, replacement)
        end
      end,
    }
    replacementInterpreter.getReplacementInterpreter = function(kind)
      if kind == 'case-preserving' then
        return case_preserving
      end
      return originalGet(kind)
    end
    replacementInterpreter.setReplacementInterpreter = function(buf, context, kind)
      originalSet(buf, context, kind)
      context.state.normalModeSearch = false
    end
    require('grug-far').setup(opts)
  end,
}
