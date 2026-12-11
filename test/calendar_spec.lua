local t = require "test.testutil"
require("test.helpers").configure()
local Calendar = require "obs.calendar"

local calendars = {}
local original_notify = vim.notify

---@param opts { parsed_date: string?, daily_dates: string[]?, weekly_dates: string[]? }
---@return table
local function make_vault(opts)
    opts = opts or {}

    return {
        opened_date = nil,
        opened_week = nil,
        parsed_query = nil,
        list_daily_dates = function()
            return opts.daily_dates or {}
        end,
        list_weekly_dates = function()
            return opts.weekly_dates or {}
        end,
        open_daily = function(vault, date_query)
            vault.opened_date = date_query
        end,
        open_weekly_for = function(vault, week)
            vault.opened_week = week
        end,
        parse_daily_date = function(vault, date_query, base_date)
            vault.parsed_query = date_query
            vault.parsed_base = base_date
            return opts.parsed_date
        end,
    }
end

---@param vault table
---@param date_query string?
---@param base_date string?
---@return obs.Calendar
local function open_calendar(vault, date_query, base_date)
    local calendar = Calendar.open(vault, date_query, base_date)
    calendars[#calendars + 1] = calendar
    return calendar
end

---@param calendar obs.Calendar
---@return string[]
local function lines(calendar)
    return vim.api.nvim_buf_get_lines(calendar._buf, 0, -1, false)
end

---@param values string[]
---@param value string
---@return boolean
local function contains(values, value)
    for _, item in ipairs(values) do
        if item == value then
            return true
        end
    end

    return false
end

t.describe("calendar", function()
    t.after_each(function()
        for _, calendar in ipairs(calendars) do
            if calendar then
                calendar:close()
            end
        end
        calendars = {}
        vim.notify = original_notify
    end)

    t.it("renders requested month", function()
        local calendar = open_calendar(
            make_vault {
                parsed_date = "2024-02-14",
            },
            "today"
        )

        t.eq("today", calendar._vault.parsed_query)
        assert(lines(calendar)[1]:find("February 2024", 1, true))
    end)

    t.it("renders aligned day cells and marks existing notes", function()
        local calendar = open_calendar(make_vault {
            daily_dates = {
                "2024-02-01",
                "2024-02-12",
            },
            parsed_date = "2024-02-14",
        })
        local rendered_lines = lines(calendar)

        for i = 1, 8 do
            t.eq(30, #rendered_lines[i])
        end
        for i = 2, 8 do
            t.eq(27, #rendered_lines[i]:sub(4))
        end

        t.eq("Wk Mo  Tu  We  Th  Fr  Sa  Su ", rendered_lines[2])
        t.eq("05 ", rendered_lines[3]:sub(1, 3))
        t.eq("07 ", rendered_lines[5]:sub(1, 3))
        t.eq(16, rendered_lines[3]:find(" 1*", 1, true))
        assert(rendered_lines[3]:find(" 2 ", 1, true))
        t.eq(4, rendered_lines[5]:find("12*", 1, true))
        assert(rendered_lines[5]:find("13 ", 1, true))
    end)

    t.it("marks existing weekly notes in the week column", function()
        local calendar = open_calendar(make_vault {
            parsed_date = "2024-02-14",
            weekly_dates = {
                "2024-W05",
                "2024-W07",
            },
        })
        local rendered_lines = lines(calendar)

        t.eq("05*", rendered_lines[3]:sub(1, 3))
        t.eq("06 ", rendered_lines[4]:sub(1, 3))
        t.eq("07*", rendered_lines[5]:sub(1, 3))
        t.eq(16, rendered_lines[3]:find(" 1 ", 1, true))
        t.eq(30, #rendered_lines[3])
    end)

    t.it("renders ISO week markers across year boundaries", function()
        local calendar = open_calendar(make_vault {
            parsed_date = "2021-01-01",
            weekly_dates = {
                "2020-W53",
            },
        })
        local rendered_lines = lines(calendar)

        t.eq("53*", rendered_lines[3]:sub(1, 3))
        t.eq("01 ", rendered_lines[4]:sub(1, 3))
    end)

    t.it("moves between months and clamps selected day", function()
        local calendar = open_calendar(make_vault {
            parsed_date = "2024-01-31",
        })

        calendar:move_months(1)

        t.eq("2024-02-29", calendar:selected_date())
        assert(lines(calendar)[1]:find("February 2024", 1, true))

        calendar:move_months(-1)

        t.eq("2024-01-29", calendar:selected_date())
        assert(lines(calendar)[1]:find("January 2024", 1, true))
    end)

    t.it("toggles mapping help", function()
        local calendar = open_calendar(make_vault {
            parsed_date = "2024-02-14",
        })

        t.eq(false, contains(lines(calendar), "? mappings"))

        calendar:toggle_help()

        t.eq(true, contains(lines(calendar), "? mappings"))
        t.eq(true, contains(lines(calendar), "h/l day    j/k week"))
        t.eq(true, contains(lines(calendar), "J/K month  <CR> open"))
        t.eq(true, contains(lines(calendar), "w weekly   q/Esc close"))

        calendar:toggle_help()

        t.eq(false, contains(lines(calendar), "? mappings"))
    end)

    t.it("maps month navigation and help keys", function()
        local calendar = open_calendar(make_vault {
            parsed_date = "2024-02-14",
        })
        local lhs = {}
        for _, mapping in
            ipairs(vim.api.nvim_buf_get_keymap(calendar._buf, "n"))
        do
            lhs[#lhs + 1] = mapping.lhs
        end

        t.eq(true, contains(lhs, "J"))
        t.eq(true, contains(lhs, "K"))
        t.eq(true, contains(lhs, "w"))
        t.eq(true, contains(lhs, "?"))
    end)

    t.it("opens selected date through the vault", function()
        local vault = make_vault {
            parsed_date = "2024-02-14",
        }
        local calendar = open_calendar(vault)

        calendar:move_days(1)
        calendar:open_selected()

        t.eq("2024-02-15", vault.opened_date)
    end)

    t.it("passes base date through to the vault", function()
        local vault = make_vault {
            parsed_date = "2024-02-14",
        }
        open_calendar(vault, "in 5 days", "2024-02-14")

        t.eq("in 5 days", vault.parsed_query)
        t.eq("2024-02-14", vault.parsed_base)
    end)

    t.it("opens on the base date when no query is given", function()
        local calendar = open_calendar(
            make_vault { parsed_date = "2024-02-14" },
            "",
            "2024-02-14"
        )

        t.eq("2024-02-14", calendar:selected_date())
    end)

    t.it("opens selected row weekly note through the vault", function()
        local vault = make_vault {
            parsed_date = "2024-02-14",
        }
        local calendar = open_calendar(vault)

        calendar:open_selected_week()

        t.eq("2024-W07", vault.opened_week)
    end)

    t.it("opens selected row weekly note across year boundaries", function()
        local vault = make_vault {
            parsed_date = "2021-01-01",
        }
        local calendar = open_calendar(vault)

        calendar:open_selected_week()

        t.eq("2020-W53", vault.opened_week)
    end)

    t.it("keeps j and k moving by one week", function()
        local calendar = open_calendar(make_vault {
            parsed_date = "2024-02-14",
        })

        vim.api.nvim_feedkeys("j", "x", false)
        t.eq("2024-02-21", calendar:selected_date())

        vim.api.nvim_feedkeys("k", "x", false)
        t.eq("2024-02-14", calendar:selected_date())
    end)

    t.it("warns and does not open for invalid initial date", function()
        local notifications = {}
        local vault = make_vault {}
        vim.notify = function(message)
            notifications[#notifications + 1] = message
        end

        local calendar = Calendar.open(vault, "last friday")

        t.eq(nil, calendar)
        t.eq({
            "Invalid daily note date: last friday",
        }, notifications)
    end)

    t.it("warns and does not open for custom daily filenames", function()
        local notifications = {}
        local vault = make_vault {
            parsed_date = "daily-2024-02-14",
        }
        vim.notify = function(message, level)
            notifications[#notifications + 1] = {
                level = level,
                message = message,
            }
        end

        local calendar = Calendar.open(vault, "")

        t.eq(nil, calendar)
        t.eq({
            {
                level = vim.log.levels.WARN,
                message = "ObsNvimDailyNote!: calendar requires YYYY-MM-DD daily filenames, got daily-2024-02-14.",
            },
        }, notifications)
    end)
end)
