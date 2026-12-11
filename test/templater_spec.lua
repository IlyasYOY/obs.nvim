local t = require "test.testutil"
local spec_utils = require "test.helpers"
spec_utils.configure()
local Templater = require "obs.templater"

t.describe("proccess files", function()
    local templater
    local temp_dir_data = spec_utils.temp_dir_fixture()

    t.it("no files", function()
        templater = Templater:new {
            home = temp_dir_data.path:expand(),
        }

        local templates = templater:list_templates()

        spec_utils.assert_list_size(templates, 0)
    end)

    t.it("not md", function()
        local kitty_file = temp_dir_data.path / "kitty.a"
        local hello_file = temp_dir_data.path / "hello.txt"
        kitty_file:touch {}
        hello_file:touch {}

        templater = Templater:new {
            home = temp_dir_data.path:expand(),
        }

        local templates = templater:list_templates()

        spec_utils.assert_list_size(templates, 0)
    end)

    t.it("md", function()
        local kitty_file = temp_dir_data.path / "kitty.md"
        local hello_file = temp_dir_data.path / "hello.md"
        kitty_file:touch {}
        hello_file:touch {}

        templater = Templater:new {
            home = temp_dir_data.path:expand(),
        }

        local templates = templater:list_templates()

        spec_utils.assert_list_size(templates, 2)
    end)

    t.it("entry structure", function()
        local kitty_file = temp_dir_data.path / "kitty.md"
        kitty_file:touch {}

        templater = Templater:new {
            home = temp_dir_data.path:expand(),
        }

        local templates = templater:list_templates()

        spec_utils.assert_list_size(templates, 1)
        spec_utils.assert_file(
            templates[1],
            "kitty",
            vim.fn.resolve(kitty_file:expand())
        )
    end)
end)

t.describe("process string", function()
    local templater
    local template
    local result

    t.it("empty string", function()
        template = ""
        templater = Templater:new {}

        result = templater:_process_for_current_buffer(template)

        t.eq("", result)
    end)

    t.it("templates present", function()
        template = "Simple template with {{date}}"
        templater = Templater:new()

        result = templater:_process_for_current_buffer(template)

        t.neq(template, result, "string was not templated")
    end)

    t.it("templates work", function()
        template = "Simple template with {{date}}"
        templater = Templater:new {}
        templater:add_var_provider("date", function()
            return "2022-12-31"
        end)

        result = templater:_process_for_current_buffer(template)

        t.eq(
            "Simple template with 2022-12-31",
            result,
            "tempate processing is wrong"
        )
    end)

    t.it("preserves percent signs from providers", function()
        template = "Simple template with {{status}}"
        templater = Templater:new {}
        templater:add_var_provider("status", function()
            return "100% done"
        end)

        result = templater:_process_for_current_buffer(template)

        t.eq("Simple template with 100% done", result)
    end)

    t.it("multiple work complex case", function()
        template = "Simple template with {{date}} {{title}}"
        templater = Templater:new {}
        templater:add_var_provider("date", function()
            return "2022-12-31"
        end)
        templater:add_var_provider("title", function()
            return "Cool Title"
        end)

        result = templater:_process_for_current_buffer(template)

        t.eq(
            "Simple template with 2022-12-31 Cool Title",
            result,
            "templates were not resolved"
        )
    end)

    t.it("templates may be overriden", function()
        template = "Simple template with {{date}}"
        templater = Templater:new {}
        templater:add_var_provider("date", function()
            return "2022-12-31"
        end)
        templater:add_var_provider("date", function()
            return "2022-12-30"
        end)

        result = templater:_process_for_current_buffer(template)

        t.eq(
            "Simple template with 2022-12-30",
            result,
            "template was not overriden"
        )
    end)

    --  Tests of users extra_providers

    t.it("can be initialized with extra_providers in opts", function()
        local custom_templater = Templater:new {
            home = ".",
            extra_providers = {
                {
                    name = "callme",
                    func = function()
                        return "custom_val"
                    end,
                },
            },
        }

        local processed =
            custom_templater:process { template = "Value: {{callme}}" }

        t.eq(
            "Value: custom_val",
            processed,
            "extra_providers from opts were not registered"
        )
    end)

    t.it(
        "does not call provider function if tag is not in template (lazy evaluation)",
        function()
            local call_count = 0
            local custom_templater = Templater:new {
                home = ".",
                extra_providers = {
                    {
                        name = "callme",
                        func = function()
                            call_count = call_count + 1
                            return "input"
                        end,
                    },
                },
            }
            local _ = custom_templater:process { template = "No tags here" }
            t.eq(0, call_count, "Provider function was called unexpectedly")

            local processed =
                custom_templater:process { template = "Tag: {{callme}}" }
            t.eq(
                1,
                call_count,
                "Provider function should be called exactly once"
            )
            t.eq("Tag: input", processed)
        end
    )

    t.it(
        "calls provider only once for multiple occurrences of the same tag",
        function()
            local call_count = 0
            local custom_templater = Templater:new {
                home = ".",
                extra_providers = {
                    {
                        name = "multi",
                        func = function()
                            call_count = call_count + 1
                            return "val"
                        end,
                    },
                },
            }

            local repeated_template = "{{multi}} {{multi}} {{multi}}"
            local processed =
                custom_templater:process { template = repeated_template }

            t.eq("val val val", processed)
            t.eq(
                1,
                call_count,
                "Provider should be called exactly once for all occurrences"
            )
        end
    )
end)
