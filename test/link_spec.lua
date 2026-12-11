local t = require "test.testutil"
local spec = require "test.helpers"
spec.configure()
local Link = require "obs.link"

---@param link obs.Link
---@param header string?
local function assert_link_header(link, header)
    t.eq(header, link.header, "wrong link header")
end

---@param link obs.Link
---@param alias string?
local function assert_link_alias(link, alias)
    t.eq(alias, link.alias, "wrong link alias")
end

---@param link obs.Link
---@param name string?
local function assert_link_name(link, name)
    t.eq(name, link.name, "wrong link name")
end

---@param link obs.Link
---@param name string?
---@param header string?
---@param alias string?
local function assert_link(link, name, header, alias)
    assert_link_name(link, name)
    assert_link_alias(link, header)
    assert_link_header(link, alias)
end

t.describe("from text", function()
    t.it("empty text", function()
        local result = Link.from_text ""

        t.neq(nil, result)
        spec.assert_list_size(result, 0)
    end)

    t.it("single link", function()
        local result = Link.from_text "[[name]]"

        t.neq(nil, result)
        spec.assert_list_size(result, 1)
        assert_link(result[1], "name")
    end)

    t.it("one-character link", function()
        local result = Link.from_text "[[a]]"

        t.neq(nil, result)
        spec.assert_list_size(result, 1)
        assert_link(result[1], "a")
    end)

    t.it("multiple links", function()
        local result = Link.from_text "[[name]] [[full name|not really]]"
        t.neq(nil, result)
        spec.assert_list_size(result, 2)
        assert_link(result[1], "name")
        assert_link(result[2], "full name", "not really")
    end)
end)

t.describe("from string", function()
    for _, wrong_link in ipairs {
        "[[kek",
        "cheburek]]",
        "[[burek]]",
        "]]che]]",
    } do
        t.it("'" .. wrong_link .. "' is wrong link", function()
            local result = Link.from_string(wrong_link)
            t.eq(nil, result, "link should not pass validation")
        end)
    end

    t.it("empty string", function()
        local result = Link.from_string ""
        t.eq(nil, result)
    end)

    t.it("raw link", function()
        local result = Link.from_string "name"
        t.neq(nil, result)
        assert(result)
        assert_link(result, "name")
    end)

    t.it("one-character raw link", function()
        local result = Link.from_string "a"
        t.neq(nil, result)
        assert(result)
        assert_link(result, "a")
    end)

    for _, header in ipairs {
        "header",
        "big header",
    } do
        t.it("with header '" .. header .. "'", function()
            local result = Link.from_string("name#" .. header)
            t.neq(nil, result ~= nil)
            assert(result)
            assert_link(result, "name", nil, header)
        end)
    end

    for _, alias in ipairs {
        "alias",
        "big alias",
    } do
        t.it("with alias '" .. alias .. "'", function()
            local result = Link.from_string("name|" .. alias)
            t.neq(nil, result)
            assert(result)
            assert_link(result, "name", alias, nil)
        end)
    end
end)

t.describe("find link", function()
    local find_link = Link.find_link_at

    t.it("no link", function()
        local link = find_link("123 [[he 345", 6)
        t.eq(nil, link, "link should not be found")
    end)

    t.it("miss link", function()
        local link = find_link("123 [[hello]] 345", 2)
        t.eq(nil, link, "link should not be found")
    end)

    for _, num in ipairs { 7, 9, 11 } do
        t.it("has link with " .. num .. " index", function()
            local link = find_link("123 [[hello]] 345", num)
            t.neq(nil, link)
            assert(link)
            assert_link(link, "hello")
        end)
    end

    t.it("has one-character link", function()
        local link = find_link("[[a]]", 3)
        t.neq(nil, link)
        assert(link)
        assert_link(link, "a")
    end)
end)

t.describe("find links in line", function()
    local find_links = Link.find_links_in_line

    t.it("finds wiki link spans", function()
        local line = "pre [[one]] and [[two|alias]]"
        local result = find_links(line, false)

        spec.assert_list_size(result, 2)
        t.eq("wiki", result[1].type)
        t.eq(
            "[[one]]",
            string.sub(line, result[1].start_col + 1, result[1].end_col + 1)
        )
        t.eq("one", result[1].link.name)
        t.eq(
            "o",
            string.sub(line, result[1].cursor_col + 1, result[1].cursor_col + 1)
        )

        t.eq("wiki", result[2].type)
        t.eq("two", result[2].link.name)
        t.eq("alias", result[2].link.alias)
    end)

    t.it("includes Markdown links only when requested", function()
        local line = "[doc](doc.md) and [[wiki]]"

        local wiki_only = find_links(line, false)
        local all_links = find_links(line, true)

        spec.assert_list_size(wiki_only, 1)
        t.eq("wiki", wiki_only[1].type)
        spec.assert_list_size(all_links, 2)
        t.eq("markdown", all_links[1].type)
        t.eq("doc", all_links[1].text)
        t.eq("doc.md", all_links[1].target)
        t.eq(
            "d",
            string.sub(
                line,
                all_links[1].cursor_col + 1,
                all_links[1].cursor_col + 1
            )
        )
        t.eq("wiki", all_links[2].type)
    end)

    t.it("includes bare http and https links only when requested", function()
        local line = "see http://example.com and https://example.org/path"

        local wiki_only = find_links(line, false)
        local all_links = find_links(line, true)

        spec.assert_list_size(wiki_only, 0)
        spec.assert_list_size(all_links, 2)
        t.eq("url", all_links[1].type)
        t.eq("http://example.com", all_links[1].target)
        t.eq(
            "h",
            string.sub(
                line,
                all_links[1].cursor_col + 1,
                all_links[1].cursor_col + 1
            )
        )
        t.eq("url", all_links[2].type)
        t.eq("https://example.org/path", all_links[2].target)
    end)

    t.it("orders wiki, Markdown, and bare URL links by position", function()
        local line = "[[wiki]] [doc](doc.md) https://example.com"
        local result = find_links(line, true)

        spec.assert_list_size(result, 3)
        t.eq("wiki", result[1].type)
        t.eq("markdown", result[2].type)
        t.eq("url", result[3].type)
    end)

    t.it("trims trailing punctuation from bare URLs", function()
        local result = find_links(
            "Visit https://example.com/path, then http://example.org/.",
            true
        )

        spec.assert_list_size(result, 2)
        t.eq("https://example.com/path", result[1].target)
        t.eq("http://example.org/", result[2].target)
    end)

    t.it("does not duplicate URLs inside Markdown links", function()
        local result = find_links("[site](https://example.com)", true)

        spec.assert_list_size(result, 1)
        t.eq("markdown", result[1].type)
        t.eq("https://example.com", result[1].target)
    end)

    t.it("treats Markdown image syntax as a Markdown link span", function()
        local line = "![link](https://vk.com/)"
        local result = find_links(line, true)

        spec.assert_list_size(result, 1)
        t.eq("markdown", result[1].type)
        t.eq("link", result[1].text)
        t.eq("https://vk.com/", result[1].target)
        t.eq(
            "l",
            string.sub(line, result[1].cursor_col + 1, result[1].cursor_col + 1)
        )
    end)

    t.it("does not include reference or other URI links", function()
        local result = find_links(
            "[ref][id] ftp://example.com mailto:name@example.com",
            true
        )

        spec.assert_list_size(result, 0)
    end)
end)
