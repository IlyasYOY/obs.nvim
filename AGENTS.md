# obs.nvim Agent Guidelines

## Project Shape
- This is a WIP Neovim Lua plugin for Obsidian-like Markdown notes.
- Runtime source lives under `lua/obs/`; specs live under `test/`.
- `lua/obs/init.lua` is the plugin entrypoint and registers the
  `:ObsNvim...` user commands.
- Core modules use module tables/classes with `new()` constructors, plus
  LSPLua annotations for public types and function contracts.
- Filesystem path handling is implemented locally in `lua/obs/utils/path.lua`
  and wrapped by `lua/obs/utils/file.lua`.

## Build/Test Commands
- `make test` - run all specs with the official Neovim 0.13.0 test harness.
- `make test-verbose` - alias for the verbose Neovim test suite.
- `make check` - run formatting checks, luacheck, all specs, and Vim help
  validation. Run this
  before considering GitHub issue work complete.
- Single spec: `make test TEST_FILE=test/vault_spec.lua`.
- Match the CI executable and harness pins at `v0.13.0`.
- `make lint` - run luacheck and stylua checks.
- `make lint_luacheck` - run luacheck only.
- `make lint_stylua` - run stylua in check mode.
- `make format` - format Lua files with stylua.
- `make help-check` - verify `doc/obs.txt` and tracked `doc/tags` agree.

## Test Environment Notes
- `test/helpers.lua` sets the local runtimepath; the harness isolates XDG
  state under `.deps/xdg` and does not install plugin dependencies.
- Keep tests isolated from the user's real vault/home. Use helpers from
  `test/helpers.lua`, especially temp fixtures and custom assertions.
- Prefer injectable providers such as `time_provider`, `date_provider`, and
  `week_provider` instead of relying on wall-clock time in tests.

## Code Style Guidelines
- Formatting is controlled by `stylua.toml`: 4 spaces, 80 columns, Unix line
  endings, `AutoPreferDouble` quotes, and `call_parentheses = "None"`.
- Put `require` calls at the top of files and bind modules to local
  variables.
- Use snake_case for variables/functions and PascalCase for class-like module
  tables or constructors.
- Use LSPLua annotations: `---@class`, `---@field`, `---@param`, and
  `---@return`.
- Prefer early returns and explicit validation. Do not silently ignore
  user-facing failures; use `vim.notify` where the surrounding code does.
- Use local `t` from `test.testutil` for test declarations and assertions.

## Implementation Patterns
- Prefer `obs.utils.path` and the local `obs.utils.file` wrapper for filesystem
  behavior in plugin code.
- Keep user interactions routed through Neovim APIs such as `vim.ui.select`,
  `vim.fn.input`, `vim.api.nvim_create_user_command`, and `vim.api.nvim_put`.
- When adding behavior to vault, journal, templater, link, or file utilities,
  add focused specs under `test/`.
- Wiki link completion lives in `lua/obs/completion.lua`, requires Neovim 0.13
  or newer, and should stay based on built-in Neovim completion
  (`completefunc` plus the `F` source in `complete`). On older Neovim versions,
  setup should leave completion disabled. Do not replace user `omnifunc`, do not
  enable `autocomplete` automatically, and keep `completion = { enabled = false }`
  as the opt-out.
- Completion candidates for `[[...]]` must insert bare note names, not bracketed
  links. The replacement start should remain after the nearest `[[` so applying
  a candidate inside `[[foo]]` preserves one pair of brackets.
- Add or update `test/completion_spec.lua` when changing completion context
  detection, candidate shape, or buffer-local attach behavior.
- Keep changes scoped to the requested behavior; avoid broad refactors unless
  they are needed to make the fix correct.

## Documentation and Release Infrastructure
- Keep README and `doc/obs.txt` user-facing behavior aligned. Regenerate help
  tags with `make help-tags` after changing help tags or headings.
- Keep GitHub templates free of example values that can be mistaken for real
  reports.
- Releases are manual through `.github/workflows/release.yml`; never create or
  push a tag unless the user explicitly asks.
