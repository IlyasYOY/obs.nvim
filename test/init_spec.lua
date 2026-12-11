local t = require "test.testutil"
require("test.helpers").configure()
local Calendar = require "obs.calendar"
local obs = require "obs"

t.describe("commands", function()
    local original_notify = vim.notify
    local original_calendar_open = Calendar.open

    t.after_each(function()
        obs.vault = nil
        Calendar.open = original_calendar_open
        vim.notify = original_notify
    end)

    t.describe("link navigation commands", function()
        local function link_calls()
            local calls = {}
            obs.vault = {
                run_if_note = function(_, callback)
                    callback()
                end,
                next_link = function(_, count, include_markdown)
                    calls[#calls + 1] = {
                        count = count,
                        include_markdown = include_markdown,
                    }
                end,
            }
            return calls
        end

        t.it(
            "registers next and previous commands with count and bang",
            function()
                local commands = vim.api.nvim_get_commands {}
                local next_command = commands.ObsNvimNextLink
                local prev_command = commands.ObsNvimPrevLink

                t.eq("0", next_command.nargs)
                t.eq("0", next_command.count)
                t.eq(true, next_command.bang)

                t.eq("0", prev_command.nargs)
                t.eq("0", prev_command.count)
                t.eq(true, prev_command.bang)
            end
        )

        t.it("moves one link forward by default", function()
            local calls = link_calls()

            vim.cmd "ObsNvimNextLink"

            t.eq({
                {
                    count = 1,
                    include_markdown = false,
                },
            }, calls)
        end)

        t.it("passes prefixed count forward", function()
            local calls = link_calls()

            vim.cmd "3ObsNvimNextLink"

            t.eq({
                {
                    count = 3,
                    include_markdown = false,
                },
            }, calls)
        end)

        t.it("moves one link backward by default", function()
            local calls = link_calls()

            vim.cmd "ObsNvimPrevLink"

            t.eq({
                {
                    count = -1,
                    include_markdown = false,
                },
            }, calls)
        end)

        t.it("passes prefixed count backward", function()
            local calls = link_calls()

            vim.cmd "3ObsNvimPrevLink"

            t.eq({
                {
                    count = -3,
                    include_markdown = false,
                },
            }, calls)
        end)

        t.it("passes bang for both directions", function()
            local calls = link_calls()

            vim.cmd "ObsNvimNextLink!"
            vim.cmd "ObsNvimPrevLink!"

            t.eq({
                {
                    count = 1,
                    include_markdown = true,
                },
                {
                    count = -1,
                    include_markdown = true,
                },
            }, calls)
        end)
    end)

    t.describe("ObsNvimTags", function()
        t.it("finds tags through the vault", function()
            local called = false
            obs.vault = {
                find_tags = function()
                    called = true
                end,
            }

            vim.cmd "ObsNvimTags"

            t.eq(true, called)
        end)
    end)

    t.describe("ObsNvimTag", function()
        t.it("accepts optional tag argument", function()
            local command = vim.api.nvim_get_commands({}).ObsNvimTag

            t.eq("?", command.nargs)
        end)

        t.it("finds tag under cursor without arguments", function()
            local called = false
            obs.vault = {
                run_if_note = function(_, callback)
                    callback()
                end,
                find_tag_under_cursor = function()
                    called = true
                end,
            }

            vim.cmd "ObsNvimTag"

            t.eq(true, called)
        end)

        t.it("finds provided tag argument", function()
            local received_tag
            obs.vault = {
                find_tag = function(_, tag)
                    received_tag = tag
                end,
            }

            vim.cmd "ObsNvimTag #work"

            t.eq("#work", received_tag)
        end)

        t.it("completes tags through the vault", function()
            local received_prefix
            obs.vault = {
                complete_tags = function(_, prefix)
                    received_prefix = prefix
                    return { "#work" }
                end,
            }

            local result = vim.fn.getcompletion("ObsNvimTag #w", "cmdline")

            t.eq("#w", received_prefix)
            t.eq({ "#work" }, result)
        end)
    end)

    t.describe("ObsNvimDailyNote", function()
        t.it("accepts optional arguments", function()
            local command = vim.api.nvim_get_commands({}).ObsNvimDailyNote

            t.eq("*", command.nargs)
        end)

        t.it("accepts count", function()
            local command = vim.api.nvim_get_commands({}).ObsNvimDailyNote

            t.eq("0", command.count)
        end)

        t.it("accepts bang", function()
            local command = vim.api.nvim_get_commands({}).ObsNvimDailyNote

            t.eq(true, command.bang)
        end)

        t.it("completes daily dates through the vault", function()
            local received_prefix
            obs.vault = {
                complete_daily_dates = function(_, prefix)
                    received_prefix = prefix
                    return { "2024-02-14" }
                end,
            }

            local result =
                vim.fn.getcompletion("ObsNvimDailyNote 2024-02", "cmdline")

            t.eq("2024-02", received_prefix)
            t.eq({ "2024-02-14" }, result)
        end)

        t.it("opens today's daily note without arguments", function()
            local received_query
            obs.vault = {
                open_daily = function(_, date_query)
                    received_query = date_query
                end,
            }

            vim.cmd "ObsNvimDailyNote"

            t.eq("", received_query)
        end)

        t.it("passes exact date text to the vault", function()
            local received_query
            obs.vault = {
                open_daily = function(_, date_query)
                    received_query = date_query
                end,
            }

            vim.cmd "ObsNvimDailyNote 2024-02-14"

            t.eq("2024-02-14", received_query)
        end)

        t.it("passes relative date text to the vault", function()
            local received_query
            obs.vault = {
                open_daily = function(_, date_query)
                    received_query = date_query
                end,
            }

            vim.cmd "ObsNvimDailyNote 2 days ago"

            t.eq("2 days ago", received_query)
        end)

        t.it("passes prefixed count as future day query", function()
            local received_query
            obs.vault = {
                open_daily = function(_, date_query)
                    received_query = date_query
                end,
            }

            vim.cmd "10ObsNvimDailyNote"

            t.eq("in 10 days", received_query)
        end)

        t.it("passes argument count as future day query", function()
            local received_query
            obs.vault = {
                open_daily = function(_, date_query)
                    received_query = date_query
                end,
            }

            vim.cmd "ObsNvimDailyNote 10"

            t.eq("in 10 days", received_query)
        end)

        t.it("opens calendar for bang without arguments", function()
            local received_vault
            local received_query
            local received_base
            obs.vault = {
                current_buffer_daily_date = function()
                    return nil
                end,
            }
            Calendar.open = function(vault, date_query, base_date)
                received_vault = vault
                received_query = date_query
                received_base = base_date
            end

            vim.cmd "ObsNvimDailyNote!"

            t.eq(obs.vault, received_vault)
            t.eq("", received_query)
            t.eq(nil, received_base)
        end)

        t.it("opens calendar focused on exact date text", function()
            local received_query
            obs.vault = {
                current_buffer_daily_date = function()
                    return nil
                end,
            }
            Calendar.open = function(_, date_query)
                received_query = date_query
            end

            vim.cmd "ObsNvimDailyNote! 2024-02-14"

            t.eq("2024-02-14", received_query)
        end)

        t.it("opens calendar focused on count date", function()
            local received_query
            obs.vault = {
                current_buffer_daily_date = function()
                    return nil
                end,
            }
            Calendar.open = function(_, date_query)
                received_query = date_query
            end

            vim.cmd "10ObsNvimDailyNote!"

            t.eq("in 10 days", received_query)
        end)

        t.it("anchors calendar on the current buffer daily date", function()
            local received_query
            local received_base
            obs.vault = {
                current_buffer_daily_date = function()
                    return "2024-02-14"
                end,
            }
            Calendar.open = function(_, date_query, base_date)
                received_query = date_query
                received_base = base_date
            end

            vim.cmd "10ObsNvimDailyNote!"

            t.eq("in 10 days", received_query)
            t.eq("2024-02-14", received_base)
        end)

        t.it(
            "warns and skips opening when count is combined with date text",
            function()
                local opened = false
                local notifications = {}
                obs.vault = {
                    open_daily = function()
                        opened = true
                    end,
                }
                vim.notify = function(message, level)
                    notifications[#notifications + 1] = {
                        level = level,
                        message = message,
                    }
                end

                vim.cmd "10ObsNvimDailyNote today"
                vim.cmd "10ObsNvimDailyNote 2024-02-14"
                vim.cmd "ObsNvimDailyNote 10 today"
                vim.cmd "ObsNvimDailyNote 10 tomorrow"

                t.eq(false, opened)
                t.eq({
                    {
                        level = vim.log.levels.WARN,
                        message = "ObsNvimDailyNote: use either a count or a date, not both.",
                    },
                    {
                        level = vim.log.levels.WARN,
                        message = "ObsNvimDailyNote: use either a count or a date, not both.",
                    },
                    {
                        level = vim.log.levels.WARN,
                        message = "ObsNvimDailyNote: use either a count or a date, not both.",
                    },
                    {
                        level = vim.log.levels.WARN,
                        message = "ObsNvimDailyNote: use either a count or a date, not both.",
                    },
                }, notifications)
            end
        )

        t.it(
            "warns and skips calendar when prefixed count is combined with date text",
            function()
                local opened = false
                local notifications = {}
                obs.vault = {}
                Calendar.open = function()
                    opened = true
                end
                vim.notify = function(message, level)
                    notifications[#notifications + 1] = {
                        level = level,
                        message = message,
                    }
                end

                vim.cmd "10ObsNvimDailyNote! 2024-02-14"
                vim.cmd "ObsNvimDailyNote! 10 today"

                t.eq(false, opened)
                t.eq({
                    {
                        level = vim.log.levels.WARN,
                        message = "ObsNvimDailyNote: use either a count or a date, not both.",
                    },
                    {
                        level = vim.log.levels.WARN,
                        message = "ObsNvimDailyNote: use either a count or a date, not both.",
                    },
                }, notifications)
            end
        )
    end)
end)
