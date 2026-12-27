-- LSP Plugins
return {
  {
    -- `lazydev` configures Lua LSP for your Neovim config, runtime and plugins
    -- used for completion, annotations and signatures of Neovim apis
    'folke/lazydev.nvim',
    ft = 'lua',
    opts = {
      library = {
        -- Load luvit types when the `vim.uv` word is found
        { path = '${3rd}/luv/library', words = { 'vim%.uv' } },
      },
    },
  },
  {
    -- Main LSP Configuration
    'neovim/nvim-lspconfig',
    dependencies = {
      -- Useful status updates for LSP.
      -- NOTE: `opts = {}` is the same as calling `require('fidget').setup({})`
      {
        'j-hui/fidget.nvim',
        opts = {
          notification = {
            override_vim_notify = true,
            window = { winblend = 0, border = 'rounded' },
          },
        },
      },
    },
    config = function()
      -- Brief aside: **What is LSP?**
      --
      -- LSP is an initialism you've probably heard, but might not understand what it is.
      --
      -- LSP stands for Language Server Protocol. It's a protocol that helps editors
      -- and language tooling communicate in a standardized fashion.
      --
      -- In general, you have a "server" which is some tool built to understand a particular
      -- language (such as `gopls`, `lua_ls`, `rust_analyzer`, etc.). These Language Servers
      -- (sometimes called LSP servers, but that's kind of like ATM Machine) are standalone
      -- processes that communicate with some "client" - in this case, Neovim!
      --
      -- LSP provides Neovim with features like:
      --  - Go to definition
      --  - Find references
      --  - Autocompletion
      --  - Symbol Search
      --  - and more!
      --
      -- Thus, Language Servers are external tools that must be installed separately from
      -- Neovim and be available on PATH.
      --
      -- If you're wondering about lsp vs treesitter, you can check out the wonderfully
      -- and elegantly composed help section, `:help lsp-vs-treesitter`

      --  This function gets run when an LSP attaches to a particular buffer.
      --    That is to say, every time a new file is opened that is associated with
      --    an lsp (for example, opening `main.rs` is associated with `rust_analyzer`) this
      --    function will be executed to configure the current buffer
      vim.api.nvim_create_autocmd('LspAttach', {
        group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
        callback = function(event)
          -- NOTE: Remember that Lua is a real programming language, and as such it is possible
          -- to define small helper and utility functions so you don't have to repeat yourself.
          --
          -- In this case, we create a function that lets us more easily define mappings specific
          -- for LSP related items. It sets the mode, buffer and description for us each time.
          local map = function(keys, func, desc, mode)
            mode = mode or 'n'
            vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
          end

          -- Jump to the definition of the word under your cursor.
          --  This is where a variable was first declared, or where a function is defined, etc.
          --  To jump back, press <C-t>.
          map('grd', require('telescope.builtin').lsp_definitions, 'Goto [D]efinition')

          -- WARN: This is not Goto Definition, this is Goto Declaration.
          --  For example, in C this would take you to the header.
          map('grD', vim.lsp.buf.declaration, 'Goto [D]eclaration')

          -- Find references for the word under your cursor.
          map('grr', require('telescope.builtin').lsp_references, 'Goto [R]eferences')

          -- Jump to the implementation of the word under your cursor.
          --  Useful when your language has ways of declaring types without an actual implementation.
          -- map('grI', require('telescope.builtin').lsp_implementations, 'Goto [I]mplementation')

          -- Fuzzy find all the symbols in your current document.
          --  Symbols are things like variables, functions, types, etc.
          -- map('<leader>ds', require('telescope.builtin').lsp_document_symbols, '[D]ocument [S]ymbols')

          -- Fuzzy find all the symbols in your current workspace.
          --  Similar to document symbols, except searches over your entire project.
          -- map('<leader>ws', require('telescope.builtin').lsp_dynamic_workspace_symbols, '[W]orkspace [S]ymbols')

          -- Execute a code action, usually your cursor needs to be on top of an error
          -- or a suggestion from your LSP for this to activate.
          map('gra', vim.lsp.buf.code_action, 'Code [A]ction', { 'n', 'x' })
          -- Rename the variable under your cursor.
          --  Most Language Servers support renaming across files, etc.
          map('grn', vim.lsp.buf.rename, '[R]e[n]ame')

          map('<leader>D', require('telescope.builtin').lsp_type_definitions, 'Type [D]efinition')

          -- The following two autocommands are used to highlight references of the
          -- word under your cursor when your cursor rests there for a little while.
          --    See `:help CursorHold` for information about when this is executed
          --
          -- When you move your cursor, the highlights will be cleared (the second autocommand).
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if client and client:supports_method('textDocument/documentHighlight', event.buf) then
            local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
            vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
              buffer = event.buf,
              group = highlight_augroup,
              callback = vim.lsp.buf.document_highlight,
            })

            vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
              buffer = event.buf,
              group = highlight_augroup,
              callback = vim.lsp.buf.clear_references,
            })

            vim.api.nvim_create_autocmd('LspDetach', {
              group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
              callback = function(event2)
                vim.lsp.buf.clear_references()
                vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
              end,
            })
          end

          -- The following code creates a keymap to toggle inlay hints in your
          -- code, if the language server you are using supports them
          --
          -- This may be unwanted, since they displace some of your code
          if client and client:supports_method('textDocument/inlayHint', event.buf) then
            map('<leader>th', function()
              vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf })
            end, '[T]oggle Inlay [H]ints')
          end

          -- ESLint: auto-fix on save via the `LspEslintFixAll` buffer command
          -- created by nvim-lspconfig's default eslint `on_attach`.
          -- NOTE: keep this here (not in the `eslint` server entry's own
          -- `on_attach`) — a custom `on_attach` there would replace the
          -- default one and the command would never be created.
          if client and client.name == 'eslint' then
            client.server_capabilities.documentFormattingProvider = true
            client.server_capabilities.documentRangeFormattingProvider = true

            vim.api.nvim_create_autocmd('BufWritePre', {
              buffer = event.buf,
              command = 'LspEslintFixAll',
            })
          end

          if vim.lsp.document_color and vim.lsp.document_color.enable then
            vim.lsp.document_color.enable(true, { bufnr = event.buf }, { style = 'virtual' })
          end
        end,
      })

      -- Rust: rust-analyzer snapshots the cargo workspace and gets its file
      -- contents from open Neovim buffers. Clean buffers changed on disk by an
      -- external tool (agent, git, mv, ...) can therefore stay stale in memory
      -- and override disk for rust-analyzer; sync them before reloading.
      local reloading_stale_buffers = false
      local function reload_stale_buffer(buf)
        if not vim.api.nvim_buf_is_loaded(buf) or vim.bo[buf].modified or vim.bo[buf].buftype ~= '' or vim.bo[buf].filetype ~= 'rust' then
          return false
        end
        local name = vim.api.nvim_buf_get_name(buf)
        if name == '' then
          return false
        end
        local stat = vim.uv.fs_stat(name)
        if not stat or stat.type ~= 'file' then
          return false
        end
        local ok, disk = pcall(vim.fn.readfile, name)
        if not ok then
          return false
        end
        local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
        if #lines == 1 and lines[1] == '' and #disk == 0 then
          return false
        end
        if vim.deep_equal(lines, disk) then
          return false
        end
        pcall(vim.api.nvim_buf_call, buf, function()
          vim.cmd 'silent! edit!'
        end)
        return true
      end

      local function reload_stale_buffers(only_buf)
        if reloading_stale_buffers then
          return
        end
        reloading_stale_buffers = true
        local ok = pcall(function()
          if only_buf then
            reload_stale_buffer(only_buf)
          else
            for _, buf in ipairs(vim.api.nvim_list_bufs()) do
              reload_stale_buffer(buf)
            end
          end
        end)
        reloading_stale_buffers = false
        if not ok then
          return
        end
      end

      local sync_events = vim.api.nvim_create_augroup('kickstart-sync-stale-buffers', { clear = true })
      vim.api.nvim_create_autocmd('FocusGained', {
        group = sync_events,
        callback = function()
          reload_stale_buffers()
        end,
      })
      vim.api.nvim_create_autocmd('BufEnter', {
        group = sync_events,
        callback = function(args)
          local buf = args.buf
          vim.schedule(function()
            if vim.api.nvim_buf_is_valid(buf) then
              reload_stale_buffers(buf)
            end
          end)
        end,
      })

      -- Rust: rust-analyzer snapshots the cargo workspace at startup, so a new
      -- module stays "unlinked" until `rust-analyzer/reloadWorkspace` runs.
      -- Trigger that automatically when the module tree changes, when a new
      -- Rust file is saved, or when an `unlinked-file` diagnostic appears. If
      -- the reload still leaves the file unlinked (rust-analyzer sometimes
      -- keeps a stale file mapping after moves), restart the client; a fresh
      -- process re-reads the module tree from disk.
      local cargo_reload_generation = 0
      local function schedule_cargo_reload()
        cargo_reload_generation = cargo_reload_generation + 1
        local generation = cargo_reload_generation
        vim.defer_fn(function()
          if generation ~= cargo_reload_generation then
            return
          end
          reload_stale_buffers()
          for _, rust_client in ipairs(vim.lsp.get_clients { name = 'rust_analyzer' }) do
            ---@diagnostic disable-next-line:param-type-mismatch
            rust_client:request('rust-analyzer/reloadWorkspace', nil, function(err)
              if err then
                vim.notify(('[rust_analyzer] reload failed: %s'):format(err), vim.log.levels.ERROR)
              end
            end, 0)
          end
        end, 500)
      end

      local function restart_rust_analyzer()
        if #vim.lsp.get_clients { name = 'rust_analyzer' } == 0 then
          return
        end
        pcall(vim.cmd, 'lsp restart rust_analyzer')
      end

      local function has_mod_declaration(buf)
        for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
          if line:match '^%s*mod%s+%w' or line:match '^%s*pub[%w_%s%(%)%:]*%s+mod%s+%w' then
            return true
          end
        end
        return false
      end

      vim.api.nvim_create_autocmd('BufNewFile', {
        group = vim.api.nvim_create_augroup('kickstart-cargo-reload-new', { clear = true }),
        pattern = '*.rs',
        callback = function(args)
          vim.b[args.buf].rust_new_file = true
        end,
      })

      vim.api.nvim_create_autocmd('BufWritePost', {
        group = vim.api.nvim_create_augroup('kickstart-cargo-reload', { clear = true }),
        pattern = { 'Cargo.toml', 'Cargo.lock', 'rust-project.json', '*.rs' },
        callback = function(args)
          local name = vim.api.nvim_buf_get_name(args.buf)
          if name:match '%.rs$' then
            local is_root = name:match '/(lib|main|mod)%.rs$' ~= nil
            local is_new = vim.b[args.buf].rust_new_file == true
            vim.b[args.buf].rust_new_file = nil
            if not (is_root or is_new or has_mod_declaration(args.buf)) then
              return
            end
          end
          schedule_cargo_reload()
        end,
      })

      vim.api.nvim_create_autocmd('DiagnosticChanged', {
        group = vim.api.nvim_create_augroup('kickstart-cargo-reload-diagnostics', { clear = true }),
        callback = function(args)
          if vim.b[args.buf].rust_unlinked_reload_done then
            return
          end
          for _, diagnostic in ipairs(args.data.diagnostics or {}) do
            local code = type(diagnostic.code) == 'table' and diagnostic.code.value or diagnostic.code
            if code == 'unlinked-file' or (diagnostic.message or ''):find('not included anywhere in the module tree', 1, true) then
              if #vim.lsp.get_clients { bufnr = args.buf, name = 'rust_analyzer' } > 0 then
                vim.b[args.buf].rust_unlinked_reload_done = true
                local buf = args.buf
                schedule_cargo_reload()
                vim.defer_fn(function()
                  if not vim.api.nvim_buf_is_valid(buf) then
                    return
                  end
                  for _, remaining in ipairs(vim.diagnostic.get(buf)) do
                    local remaining_code = type(remaining.code) == 'table' and remaining.code.value or remaining.code
                    if remaining_code == 'unlinked-file' or (remaining.message or ''):find('not included anywhere in the module tree', 1, true) then
                      restart_rust_analyzer()
                      return
                    end
                  end
                end, 4000)
              end
              return
            end
          end
        end,
      })

      -- Aliases for the legacy nvim-lspconfig commands removed upstream.
      vim.api.nvim_create_user_command('LspInfo', function()
        vim.cmd.checkhealth 'vim.lsp'
      end, { desc = 'Alias: :checkhealth vim.lsp' })
      vim.api.nvim_create_user_command('LspLog', function()
        vim.cmd.edit(vim.lsp.log.get_filename())
      end, { desc = 'Alias: open the LSP log file' })

      -- Enable the following language servers
      --  Feel free to add/remove any LSPs that you want here. They will automatically be installed.
      --
      --  Add any additional override configuration in the following tables. Available keys are:
      --  - cmd (table): Override the default command used to start the server
      --  - filetypes (table): Override the default list of associated filetypes for the server
      --  - capabilities (table): Override fields in capabilities. Can be used to disable certain LSP features.
      --  - settings (table): Override the default settings passed when initializing the server.
      --        For example, to see the options for `lua_ls`, you could go to: https://luals.github.io/wiki/settings/

      -- Vue 3 (hybrid mode): `vue_ls` serves template/style blocks, `vtsls`
      -- with `@vue/typescript-plugin` serves script blocks (including TS).
      -- NOTE: `tsc` (TS 7 native LSP) cannot do hybrid mode — `vue_ls` only
      -- forwards to `ts_ls`/`vtsls`/`typescript-tools` — so `vtsls` replaces
      -- `tsc` here. To revert, swap `vtsls` back to `tsc = {}`.
      -- pnpm global shims record the installed entrypoint in a trailing
      -- `# cmd-shim-target=...` comment. Resolve package roots from that instead
      -- of hard-coding pnpm's hashed global store paths.
      local function pnpm_package_dir(bin)
        local shim = vim.fn.exepath(bin)
        if shim == '' then
          return nil
        end
        local file = io.open(shim, 'r')
        if not file then
          return nil
        end
        local content = file:read '*a'
        file:close()
        local target = content and content:match '# cmd%-shim%-target=([^\r\n]+)'
        if not target then
          return nil
        end
        return vim.fs.normalize(vim.fs.dirname(vim.fs.dirname(target)))
      end

      local vue_language_server_path = pnpm_package_dir 'vue-language-server'
      local typescript_package_path = pnpm_package_dir 'tsc'
      local vue_tsdk = typescript_package_path and (typescript_package_path .. '/lib') or nil
      local vue_plugin = vue_language_server_path
          and {
            name = '@vue/typescript-plugin',
            location = vue_language_server_path,
            languages = { 'vue' },
            configNamespace = 'typescript',
          }
        or nil

      local servers = {
        -- ... etc. See `:help lspconfig-all` for a list of all the pre-configured LSPs
        vtsls = {
          settings = {
            vtsls = {
              tsserver = {
                globalPlugins = vue_plugin and { vue_plugin } or {},
              },
            },
          },
          filetypes = { 'typescript', 'javascript', 'javascriptreact', 'typescriptreact', 'vue' },
        },
        vue_ls = {
          -- @vue/language-server 2.x crashes on `initialize` without `initializationOptions.typescript` (it reads `.typescript` of undefined). Send the TS SDK path like the VSCode client does.
          init_options = vue_tsdk and {
            typescript = {
              tsdk = vue_tsdk,
            },
          } or {},
          -- Prefer each project's own TypeScript over the bundled one, mirroring how VSCode resolves the workspace TS version.
          -- NOTE: `on_new_config` (not `on_attach`) so nvim-lspconfig's defaults stay intact.
          on_new_config = function(new_config, new_root_dir)
            local project_tsdk = new_root_dir .. '/node_modules/typescript/lib'
            if vim.fn.isdirectory(project_tsdk) == 1 then
              new_config.init_options.typescript.tsdk = project_tsdk
            end
          end,
        },
        emmet_language_server = {
          filetypes = { 'typescript', 'css', 'html', 'javascript', 'javascriptreact', 'typescriptreact', 'vue' },
        },
        eslint = {
          settings = {
            -- helps eslint find the eslintrc when it's placed in a subfolder instead of the cwd root
            experimental = {
              useFlatConfig = true,
            },
            workingDirectory = { mode = 'auto' },
          },
        },
        -- angularls = {},
        -- tailwindcss = {},
        html = {},
        cssls = {},
        -- Rust: installed via rustup; diagnostics, completions, go-to-definition
        -- and formatting all come from rust-analyzer.
        -- NOTE: the workspace reloads automatically when the module tree
        -- changes (saving a Cargo/mod/lib/main file or a `mod` declaration), a
        -- new Rust file is saved, or an `unlinked-file` diagnostic appears.
        -- Do NOT silence the `unlinked-file` diagnostic — it is the signal that
        -- a reload is needed.
        -- Use rust-analyzer's own file watcher: Neovim's client-side watcher has
        -- unreliable recursive watching on macOS, which leaves rust-analyzer with
        -- stale file mappings after moves/renames.
        rust_analyzer = {
          settings = {
            ['rust-analyzer'] = {
              files = { watcher = 'server' },
            },
          },
          -- Replace nvim-lspconfig's default on_attach, which only creates the
          -- now-unused `:LspCargoReload` command.
          on_attach = function() end,
        },
        -- stylua = {},
        lua_ls = {
          on_init = function(client)
            if client.workspace_folders then
              local path = client.workspace_folders[1].name
              if path ~= vim.fn.stdpath 'config' and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc')) then
                return
              end
            end

            client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua, {
              runtime = {
                version = 'LuaJIT',
                path = {
                  'lua/?.lua',
                  'lua/?/init.lua',
                },
              },
              workspace = {
                checkThirdParty = false,
              },
            })
          end,
          settings = {
            Lua = {
              completion = {
                callSnippet = 'Replace',
              },
              -- You can toggle below to ignore Lua_LS's noisy `missing-fields` warnings
              -- diagnostics = { disable = { 'missing-fields' } },
            },
          },
        },
      }

      -- Language servers are installed outside Neovim and resolved from PATH.
      -- SourceKit ships with the Swift toolchain.
      servers.sourcekit = {}

      for name, server in pairs(servers) do
        vim.lsp.config(name, server)
        vim.lsp.enable(name)
      end
    end,
  },
}
-- vim: ts=2 sts=2 sw=2 et
