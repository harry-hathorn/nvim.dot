-- debug.lua
--
-- Shows how to use the DAP plugin to debug your code.
--
-- Primarily focused on configuring the debugger for Go, but can
-- be extended to other languages as well. That's why it's called
-- kickstart.nvim and not kitchen-sink.nvim ;)

return {
	-- NOTE: Yes, you can install new plugins here!
	'mfussenegger/nvim-dap',
	-- NOTE: And you can specify dependencies as well
	dependencies = {
		-- Creates a beautiful debugger UI
		'rcarriga/nvim-dap-ui',

		-- Required dependency for nvim-dap-ui
		'nvim-neotest/nvim-nio',

		-- Installs the debug adapters for you
		'mason-org/mason.nvim',
		'jay-babu/mason-nvim-dap.nvim',

		-- Add your own debuggers here
		'leoluz/nvim-dap-go',
	},
	keys = {
		-- Basic debugging keymaps, feel free to change to your liking!
		{
			'<F5>',
			function()
				-- Build .NET solution before debugging
				local solutions = vim.fn.glob(vim.fn.getcwd() .. '/*.sln', true, true)
				if #solutions > 0 then
					-- Build solution, continue even if tests fail (only main code errors block debugging)
					local result = vim.fn.system('dotnet build "' .. solutions[1] .. '" --configuration Debug --no-restore 2>&1 | grep -v "warning CS" || true')
					-- Check for actual build errors (not warnings or test failures)
					if result:match('error CS') or result:match('Build FAILED') then
						vim.notify('Build failed:\n' .. result, vim.log.levels.ERROR)
						return
					end
				end
				require('dap').continue()
			end,
			desc = 'Debug: Build & Start/Continue',
		},
		{
			'<F1>',
			function()
				require('dap').step_into()
			end,
			desc = 'Debug: Step Into',
		},
		{
			'<F2>',
			function()
				require('dap').step_over()
			end,
			desc = 'Debug: Step Over',
		},
		{
			'<F3>',
			function()
				require('dap').step_out()
			end,
			desc = 'Debug: Step Out',
		},
		{
			'<leader>b',
			function()
				require('dap').toggle_breakpoint()
			end,
			desc = 'Debug: Toggle Breakpoint',
		},
		{
			'<leader>B',
			function()
				require('dap').set_breakpoint(vim.fn.input 'Breakpoint condition: ')
			end,
			desc = 'Debug: Set Breakpoint',
		},
		-- Toggle to see last session result. Without this, you can't see session output in case of unhandled exception.
		{
			'<F7>',
			function()
				require('dapui').toggle()
			end,
			desc = 'Debug: See last session result.',
		},
	},
	config = function()
		local dap = require 'dap'
		local dapui = require 'dapui'

		require('mason-nvim-dap').setup {
			-- Makes a best effort to setup the various debuggers with
			-- reasonable debug configurations
			automatic_installation = true,

			-- You can provide additional configuration to the handlers,
			-- see mason-nvim-dap README for more information
			handlers = {},

			-- You'll need to check that you have the required things installed
			-- online, please don't ask me how to install them :)
			ensure_installed = {
				-- Update this to ensure that you have the debuggers for the langs you want
				'delve',
				'js-debug-adapter',
				'netcoredbg',
				'codelldb',
			},
		}

		-- Dap UI setup
		-- For more information, see |:help nvim-dap-ui|
		dapui.setup {
			-- Set icons to characters that are more likely to work in every terminal.
			--    Feel free to remove or use ones that you like more! :)
			--    Don't feel like these are good choices.
			icons = { expanded = '▾', collapsed = '▸', current_frame = '*' },
			controls = {
				icons = {
					pause = '⏸',
					play = '▶',
					step_into = '⏎',
					step_over = '⏭',
					step_out = '⏮',
					step_back = 'b',
					run_last = '▶▶',
					terminate = '⏹',
					disconnect = '⏏',
				},
			},
		}

		-- Change breakpoint icons
		vim.api.nvim_set_hl(0, 'DapBreak', { fg = '#e51400' })
		vim.api.nvim_set_hl(0, 'DapStop', { fg = '#ffcc00' })
		local breakpoint_icons = vim.g.have_nerd_font
		    and { Breakpoint = '🕸️', BreakpointCondition = '', BreakpointRejected = '', LogPoint = '', Stopped =
		    '👻' }
		    or { Breakpoint = '●', BreakpointCondition = '⊜', BreakpointRejected = '⊘', LogPoint = '◆', Stopped =
		    '⭔' }
		for type, icon in pairs(breakpoint_icons) do
			local tp = 'Dap' .. type
			local hl = (type == 'Stopped') and 'DapStop' or 'DapBreak'
			vim.fn.sign_define(tp, { text = icon, texthl = hl, numhl = hl })
		end

		dap.listeners.after.event_initialized['dapui_config'] = dapui.open
		dap.listeners.before.event_terminated['dapui_config'] = dapui.close
		dap.listeners.before.event_exited['dapui_config'] = dapui.close
	dap.listeners.before.event_disconnect['dapui_config'] = dapui.close

		-- Install golang specific config
		require('dap-go').setup {
			delve = {
				-- On Windows delve must be run attached or it crashes.
				-- See https://github.com/leoluz/nvim-dap-go/blob/main/README.md#configuring
				detached = vim.fn.has 'win32' == 0,
			},
		}

		-- TypeScript/JavaScript debugger configuration
		dap.adapters['pwa-node'] = {
			type = 'server',
			host = 'localhost',
			port = '${port}',
			executable = {
				command = 'node',
				args = { vim.fn.stdpath 'data' .. '/mason/packages/js-debug-adapter/js-debug/src/dapDebugServer.js', '${port}' },
			},
		}

		for _, language in ipairs { 'typescript', 'javascript' } do
			dap.configurations[language] = {
				{
					type = 'pwa-node',
					request = 'launch',
					name = 'Debug NestJS (npm run start:debug)',
					cwd = '${workspaceFolder}',
					runtimeExecutable = 'npm',
					runtimeArgs = { 'run', 'start:debug' },
					console = 'integratedTerminal',
					skipFiles = { '<node_internals>/**' },
				},
				{
					type = 'pwa-node',
					request = 'attach',
					name = 'Attach to process',
					processId = require('dap.utils').pick_process,
					cwd = '${workspaceFolder}',
					skipFiles = { '<node_internals>/**' },
				},
			}
		end

		-- Rust debugger adapter (codelldb)
		dap.adapters.codelldb = {
			type = 'server',
			port = '${port}',
			executable = {
				command = vim.fn.stdpath 'data' .. '/mason/packages/codelldb/extension/adapter/codelldb',
				args = { '--port', '${port}' },
			},
		}

		dap.configurations.rust = {
			{
				type = 'codelldb',
				request = 'launch',
				name = 'Debug file',
				program = function()
					return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/target/debug/', 'file')
				end,
				cwd = '${workspaceFolder}',
				stopOnEntry = false,
			},
			{
				type = 'codelldb',
				request = 'launch',
				name = 'Debug test',
				program = function()
					return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/target/debug/deps/', 'file')
				end,
				cwd = '${workspaceFolder}',
				stopOnEntry = false,
				args = function()
					local test_name = vim.fn.input 'Test name (leave empty for all): '
					return test_name ~= '' and { '--test-threads', '1', test_name } or { '--test-threads', '1' }
				end,
			},
		}

		-- C#/.NET debugger adapter
		dap.adapters['coreclr'] = {
			type = 'executable',
			command = vim.fn.stdpath 'data' .. '/mason/bin/netcoredbg',
			args = { '--interpreter=vscode' },
		}

		-- C# debugger configuration - auto-discover all projects
		dap.configurations.cs = (function()
			local cwd = vim.fn.getcwd()
			local proj_files = vim.fn.globpath(cwd, '**/*.csproj', true, true)
			local configs = {}

			local function find_dll(proj_dir, proj_name)
				local frameworks = { 'net9.0', 'net8.0', 'net7.0', 'net6.0' }

				for _, fw in ipairs(frameworks) do
					local dll_path = proj_dir .. '/bin/Debug/' .. fw .. '/' .. proj_name .. '.dll'
					if vim.fn.filereadable(dll_path) == 1 then
						return dll_path
					end
				end
				return nil
			end

			-- Read launchSettings.json to get URLs and environment variables
			local function read_launch_settings(proj_dir)
				local launch_settings = proj_dir .. '/Properties/launchSettings.json'
				if vim.fn.filereadable(launch_settings) == 0 then
					return { urls = {} }
				end

				local content = vim.fn.readfile(launch_settings)
				local settings_text = table.concat(content, '\n')

				-- Extract URLs from launchSettings.json
				local urls = {}
				for url in settings_text:gmatch('"applicationUrl":%s*"([^"]+)"') do
					table.insert(urls, url)
				end
				for url in settings_text:gmatch('"https?://[^"]*"') do
					local cleaned = url:gsub('"', '')
					table.insert(urls, cleaned)
				end

				return { urls = urls }
			end

			for _, proj_file in ipairs(proj_files) do
				local proj_name = vim.fn.fnamemodify(proj_file, ':t:r')
				local proj_dir = vim.fn.fnamemodify(proj_file, ':h')
				local dll_path = find_dll(proj_dir, proj_name)
				local launch_settings = read_launch_settings(proj_dir)

				if dll_path then
					local config = {
						type = 'coreclr',
						name = 'Launch: ' .. proj_name,
						request = 'launch',
						program = dll_path,
						cwd = proj_dir,  -- Run from project directory (where appsettings are)
						-- Set Development environment (standard for local debugging)
						env = {
							ASPNETCORE_ENVIRONMENT = 'Development',
							DOTNET_ENVIRONMENT = 'Development',
						},
					}
					-- Add launch URL if found in launchSettings.json
					if #launch_settings.urls > 0 then
						config.args = { '--urls', launch_settings.urls[1] }
					end
					table.insert(configs, config)
				else
					table.insert(configs, {
						type = 'coreclr',
						name = 'Launch (prompt): ' .. proj_name,
						request = 'launch',
						program = function()
							return vim.fn.input('Path to dll for ' .. proj_name .. ': ', proj_dir .. '/bin/Debug/', 'file')
						end,
						cwd = proj_dir,  -- Run from project directory
						-- Set Development environment
						env = {
							ASPNETCORE_ENVIRONMENT = 'Development',
							DOTNET_ENVIRONMENT = 'Development',
						},
					})
				end
			end

			return configs
		end)()
	end,
}
