local t = require "test.testutil"
require("test.helpers").configure()
local Tag = require "obs.tag"

t.describe("normalize tag", function()
    t.it("strips leading hashes, quotes, and space", function()
        t.eq("work", Tag.normalize [[ "#work" ]])
        t.eq("work", Tag.normalize "work")
        t.eq(nil, Tag.normalize "#")
        t.eq(nil, Tag.normalize "")
    end)

    t.it("rejects all-numeric tags", function()
        t.eq(nil, Tag.normalize "#123")
        t.eq(nil, Tag.normalize "123")
        t.eq("123abc", Tag.normalize "#123abc")
    end)
end)

t.describe("find tag at position", function()
    t.it("finds a tag under the cursor", function()
        local text = "before #work after"
        local tag_start = string.find(text, "#work", 1, true)

        t.eq("work", Tag.find_at(text, tag_start))
        t.eq("work", Tag.find_at(text, tag_start + 2))
    end)

    t.it("does not find a tag outside the cursor position", function()
        local text = "before #work after"

        t.eq(nil, Tag.find_at(text, 1))
    end)

    t.it("finds slashed tags", function()
        local text = "before #parent/child after"
        local tag_start = string.find(text, "child", 1, true)

        t.eq("parent/child", Tag.find_at(text, tag_start))
    end)

    t.it("does not find all-numeric tags", function()
        local text = "Issue #123"
        local tag_start = string.find(text, "#123", 1, true)

        t.eq(nil, Tag.find_at(text, tag_start))
    end)

    t.it("ignores tags inside brackets and fenced code", function()
        local bracket_text = "[#ignored] #real"
        local bracket_tag = string.find(bracket_text, "#ignored", 1, true)
        local real_tag = string.find(bracket_text, "#real", 1, true)

        t.eq(nil, Tag.find_at(bracket_text, bracket_tag))
        t.eq("real", Tag.find_at(bracket_text, real_tag))

        local fence_text = table.concat({
            "```lua",
            "#ignored",
            "```",
        }, "\n")
        local fence_tag = string.find(fence_text, "#ignored", 1, true)

        t.eq(nil, Tag.find_at(fence_text, fence_tag))
    end)

    t.it("ignores tags inside inline code", function()
        local text = "Use `#ignored` before #real"
        local code_tag = string.find(text, "#ignored", 1, true)
        local real_tag = string.find(text, "#real", 1, true)

        t.eq(nil, Tag.find_at(text, code_tag))
        t.eq("real", Tag.find_at(text, real_tag))
    end)

    t.it("finds non-ASCII tags", function()
        local text = "before #работа after"
        local tag_start = string.find(text, "#работа", 1, true)
        local tag_middle = string.find(text, "бота", 1, true)

        t.eq("работа", Tag.find_at(text, tag_start))
        t.eq("работа", Tag.find_at(text, tag_middle))
    end)
end)

t.describe("tags from text", function()
    t.it("returns no tags for empty text", function()
        t.eq({}, Tag.from_text "")
    end)

    t.it("parses YAML array tags before body tags", function()
        local text = table.concat({
            "---",
            "tags: [foo, \"#bar\", 'baz/qux']",
            "---",
            "#body",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({ "foo", "bar", "baz/qux", "body" }, tags)
    end)

    t.it("parses YAML scalar tags", function()
        local text = table.concat({
            "---",
            "tags: foo #bar baz/qux",
            "---",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({ "foo", "bar", "baz/qux" }, tags)
    end)

    t.it("parses YAML block list tags", function()
        local text = table.concat({
            "---",
            "tags:",
            "  - foo",
            [[  - "#bar"]],
            "other:",
            "  - not-a-tag",
            "---",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({ "foo", "bar" }, tags)
    end)

    t.it("parses inline tags with punctuation boundaries", function()
        local text = table.concat({
            "#one, (#two). #parent/child #tag-name #tag_name;",
            "foo#skip [[note#header]] https://example.com/#anchor",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({
            "one",
            "two",
            "parent/child",
            "tag-name",
            "tag_name",
        }, tags)
    end)

    t.it("ignores all-numeric inline tags", function()
        local tags = Tag.from_text "Issue #123 and PR #456, but #work remains"

        t.eq({ "work" }, tags)
    end)

    t.it("parses non-ASCII inline tags", function()
        local tags =
            Tag.from_text "#работа #プロジェクト #дело/проект #тег-name, #work"

        t.eq({
            "работа",
            "プロジェクト",
            "дело/проект",
            "тег-name",
            "work",
        }, tags)
    end)

    t.it("rejects inline tags after non-ASCII tag characters", function()
        local tags = Tag.from_text "слово#skip #real"

        t.eq({ "real" }, tags)
    end)

    t.it("ignores inline tags inside Markdown link labels", function()
        local text = "Сделал новью небольшую доработку в Minuet, получилось интересно: "
            .. "[feat: add Fidget component for displaying Minuet request status "
            .. "by IlyasYOY · Pull Request #99 · milanglacier/minuet-ai.nvim]"
            .. "(https://github.com/milanglacier/minuet-ai.nvim/pull/99). "
            .. "Надеюсь, что она попадет в main."

        local tags = Tag.from_text(text)

        t.eq({}, tags)
    end)

    t.it("ignores inline tags inside balanced brackets", function()
        local tags = Tag.from_text "[this is #not-a-tag]"

        t.eq({}, tags)
    end)

    t.it("keeps inline tags outside balanced brackets", function()
        local tags = Tag.from_text "#real [#ignored] #also-real"

        t.eq({ "real", "also-real" }, tags)
    end)

    t.it(
        "does not ignore inline tags after unmatched opening bracket",
        function()
            local tags = Tag.from_text "[before #tag"

            t.eq({ "tag" }, tags)
        end
    )

    t.it("ignores inline tags inside fenced code blocks", function()
        local text = table.concat({
            "#outside",
            "```lua",
            "if #tags > 3 then",
            '    print "#ignored"',
            "end",
            "```",
            "#after",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({ "outside", "after" }, tags)
    end)

    t.it("ignores inline tags inside inline code", function()
        local tags =
            Tag.from_text "Use `#include` and ``#todo`` before #real `#kept"

        t.eq({ "real", "kept" }, tags)
    end)

    t.it("deduplicates tags in first-seen order", function()
        local text = table.concat({
            "---",
            "tags: [#one, two]",
            "---",
            "#one #two #three #three",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({ "one", "two", "three" }, tags)
    end)

    t.it("ignores frontmatter that does not start the note", function()
        local text = table.concat({
            "Intro",
            "---",
            "tags: [yaml]",
            "---",
            "#body",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({ "body" }, tags)
    end)

    t.it("ignores unterminated frontmatter", function()
        local text = table.concat({
            "---",
            "tags: [yaml]",
            "#body",
        }, "\n")

        local tags = Tag.from_text(text)

        t.eq({ "body" }, tags)
    end)
end)
