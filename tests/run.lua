local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
-- Only the repository and built-in runtime contribute queries or plugins.
vim.opt.runtimepath = { root, vim.env.VIMRUNTIME }
vim.opt.packpath = {}

local parser_dir = vim.env.HMTS_TEST_PARSER_DIR or (root .. "/tests/.deps/parser")
local available = {}
for _, lang in ipairs({ "nix", "lua", "bash", "css", "fish", "javascript", "ssh_config", "xml", "nginx" }) do
	local path = parser_dir .. "/" .. lang .. ".so"
	if vim.fn.filereadable(path) == 1 then
		vim.treesitter.language.add(lang, { path = path })
		available[lang] = true
	end
end
for _, lang in ipairs({ "nix", "lua", "bash", "css" }) do
	assert(
		available[lang],
		"Missing " .. lang .. ".so in " .. parser_dir .. "; run make test-parsers or set PARSER_DIR"
	)
end

-- nvim-treesitter normally supplies these filetype aliases.
vim.treesitter.language.register("bash", { "sh", "zsh" })

local handlers, registrations = {}, {}
for _, kind in ipairs({ "predicate", "directive" }) do
	local key = "add_" .. kind
	registrations[key] = vim.treesitter.query[key]
	vim.treesitter.query[key] = function(name, handler, opts)
		handlers[name] = handler
		return registrations[key](name, handler, opts)
	end
end
vim.cmd("runtime plugin/hmts.lua")
for key, original in pairs(registrations) do
	vim.treesitter.query[key] = original
end
assert(handlers["hmts-path?"], "plugin did not register hmts-path?")
assert(handlers["hmts-inject!"], "plugin did not register hmts-inject!")
local query_files = vim.treesitter.query.get_files("nix", "injections")
assert(vim.tbl_contains(query_files, root .. "/queries/nix/injections.scm"), "shipped query missing from runtime")
local injections = assert(vim.treesitter.query.get("nix", "injections"), "shipped injections query did not load")

local passed, failed = 0, 0
local function test(name, fn)
	if vim.env.HMTS_TEST_FILTER and not name:find(vim.env.HMTS_TEST_FILTER, 1, true) then
		return
	end
	local ok, err = pcall(fn)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function equal(actual, expected, message)
	assert(
		vim.deep_equal(actual, expected),
		(message or "unexpected result") .. ": expected " .. vim.inspect(expected) .. ", got " .. vim.inspect(actual)
	)
end

local function with_source(source, fn)
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(source, "\n", { plain = true }))
	local ok, err = pcall(function()
		local parser = vim.treesitter.get_parser(buf, "nix")
		local tree = parser:parse(true)[1]
		fn(buf, parser, tree:root())
	end)
	vim.api.nvim_buf_delete(buf, { force = true })
	assert(ok, err)
end

local function nodes(capture)
	return type(capture) == "table" and capture or { capture }
end

-- These probes use captured TSNodes, but exercise both Neovim match-table APIs directly.
with_source(
	[[{ home.file."first.lua".text = ''return 1''; home.file."last.sh".text = ''echo ok''; unrelated = ''none''; }]],
	function(buf, _, tree)
		local captured = {}
		local paths = vim.treesitter.query.parse("nix", "(binding attrpath: (attrpath) @path)")
		for _, node in paths:iter_captures(tree, buf) do
			captured[#captured + 1] = node
		end
		equal(#captured, 3, "capture fixture")
		local first, last, unrelated = unpack(captured)
		local function path(capture)
			return handlers["hmts-path?"]({ [1] = capture }, 0, buf, { "hmts-path?", 1, "home", "file", ".*", "text" })
		end
		local function language(capture)
			local metadata = {}
			handlers["hmts-inject!"]({ [1] = capture }, 0, buf, { "hmts-inject!", 1 }, metadata)
			return metadata["injection.language"]
		end
		for _, case in ipairs({
			{ "single node", first, true, "lua" },
			{ "capture array", { first }, true, "lua" },
			{ "last node wins", { first, last }, true, "bash" },
			{ "last node wins reversed", { last, first }, true, "lua" },
			{ "not any node", { first, unrelated }, false },
			{ "not all nodes", { unrelated, first }, true, "lua" },
			{ "empty capture", {}, false },
			{ "nil capture", nil, false },
			{ "invalid number", 42, false },
			{ "invalid string", "node", false },
			{ "invalid boolean", false, false },
			{ "invalid map", { invalid = true }, false },
			{ "invalid list", { "node" }, false },
			{ "invalid last node", { first, false }, false },
			{ "valid last node", { false, first }, true, "lua" },
		}) do
			test("predicate " .. case[1], function()
				equal(path(case[2]), case[3])
			end)
			test("directive " .. case[1], function()
				equal(language(case[2]), case[4])
			end)
		end
		local roots = vim.treesitter.query.parse("nix", "(" .. tree:type() .. ") @root")
		local _, root_node = roots:iter_captures(tree, buf)()
		for i, capture in ipairs({ root_node, { root_node } }) do
			test("root capture has no binding " .. (i == 1 and "single" or "array"), function()
				equal(path(capture), false)
				equal(language(capture), nil)
			end)
		end
	end
)

for _, pattern in ipairs({
	"(foo|foobar)",
	"(foobar|foo)",
	"foo.{-}",
	"\\v(foo|foobar)",
	"\\m\\(foo\\|foobar\\)",
	"\\Mfoobar",
	"\\Vfoobar",
}) do
	test("whole-segment regex " .. pattern, function()
		with_source([[{ programs.wezterm.foobar = "content"; }]], function(buf, _, tree)
			local query = vim.treesitter.query.parse(
				"nix",
				'(binding attrpath: (attrpath) @_path (#hmts-path? @_path "programs" "wezterm" '
					.. string.format("%q", pattern)
					.. "))"
			)
			local count = 0
			for _ in query:iter_matches(tree, buf) do
				count = count + 1
			end
			equal(count, 1, "regex must be anchored during matching, not after choosing an alternative")
		end)
	end)
end

local metadata_only = {}
for _, case in ipairs(dofile(root .. "/tests/cases.lua")) do
	test(case.name, function()
		with_source(case.source, function(buf, parser, tree)
			equal(tree:has_error(), case.malformed == true, "Nix fixture syntax")
			local found, fragments = {}, 0
			for _, match, metadata in injections:iter_matches(tree, buf, 0, -1, { all = true }) do
				local lang = metadata["injection.language"]
				for id, capture in pairs(match) do
					if injections.captures[id] == "injection.language" then
						local list = nodes(capture)
						lang = vim.treesitter.get_node_text(list[#list], buf, { metadata = metadata[id] })
					end
				end
				for id, capture in pairs(match) do
					if injections.captures[id] == "injection.content" and lang then
						found[lang] = true
						fragments = fragments + #nodes(capture)
					end
				end
			end
			equal(found, case.lang and { [case.lang] = true } or {}, "shipped query languages")
			local children = parser:children()
			if case.lang and available[case.lang] then
				local child = assert(children[case.lang], "missing real " .. case.lang .. " LanguageTree child")
				assert(#child:trees() > 0, "injection child was not parsed")
				if case.clean_child then
					for _, child_tree in ipairs(child:trees()) do
						assert(not child_tree:root():has_error(), "injection did not parse as " .. case.lang)
					end
				end
				if case.fragments then
					assert(fragments >= case.fragments, "lost injected string fragments")
					local regions = child:included_regions()
					equal(#regions, 1, "fragments should be combined into one tree")
					assert(#regions[1] >= case.fragments, "child lost interpolation-separated regions")
				end
			elseif case.lang then
				metadata_only[case.lang] = true
			else
				equal(children, {}, "unexpected LanguageTree injection")
			end
		end)
	end)
end
test("mixed injections stay inside strings and update after edits", function()
	with_source(
		[[{
  annotated = /* lua */ ''
    local value = 1
  '';
  ordinary = "not injected";
  programs.zsh.initContent = ''
    echo regression
  '';
  home.file."test.lua".text = ''
    return 2
  '';
}]],
		function(buf, parser)
			local function language(row)
				return parser:language_for_range({ row, 4, row, 5 }):lang()
			end
			equal(language(2), "lua")
			equal(language(4), "nix")
			equal(language(6), "bash")
			equal(language(9), "lua")
			vim.api.nvim_buf_set_lines(
				buf,
				8,
				10,
				false,
				{ "  home.file.\"test.css\".text = ''", "    body { color: red; }" }
			)
			parser:parse(true)
			equal(language(2), "lua", "annotation must survive a different injection's edit")
			equal(language(9), "css", "filename edits must update the injected language")
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '{ ordinary = "no injections"; }' })
			parser:parse(true)
			equal(parser:children(), {}, "removed injections must not leave stale child trees")
		end
	)
end)

for _, fixture in ipairs({
	{ "probe.lua", "return 1", "lua" },
	{ "probe.sh", "echo regression", "bash" },
	{ "probe.css", "body { color: red; }", "css" },
	{ ".bashrc", "echo regression", "bash" },
	{ ".bash_profile", "echo regression", "bash" },
	{ ".profile", "echo regression", "bash" },
	{ "bashrc", "echo regression", "bash" },
	{ "PKGBUILD", "echo regression", "bash" },
	{ "probe.bash", "echo regression", "bash" },
}) do
	test("source-string filename injection " .. fixture[1], function()
		local source = '{ home.file."' .. fixture[1] .. "\" = { text = ''" .. fixture[2] .. "''; }; }"
		local parser = vim.treesitter.get_string_parser(source, "nix")
		parser:parse(true)
		local child = assert(parser:children()[fixture[3]], "source-string parser did not inject " .. fixture[3])
		assert(#child:trees() > 0 and not child:trees()[1]:root():has_error(), "invalid injected tree")
	end)
end

test("filename callbacks do not leak buffers or change the source", function()
	vim.filetype.add({
		extension = {
			hmts_throw = function()
				error("test filename callback failure")
			end,
		},
	})
	local source = [[{ home.file."test.hmts_throw".text = ''return 1''; home.file.".bashrc".text = ''echo ok''; }]]
	with_source(source, function(buf, _, tree)
		local before = vim.api.nvim_list_bufs()
		for _ = 1, 3 do
			for _ in injections:iter_matches(tree, buf) do
			end
		end
		equal(vim.api.nvim_list_bufs(), before, "temporary filename buffers must be deleted even after errors")
		equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { source }, "filename detection changed the Nix source")
	end)
end)

test("highlighter redraw cleans legacy filename buffers after textlock", function()
	local original = vim.api.nvim_get_current_buf()
	with_source([[{ home.file.".bashrc".text = ''echo before''; }]], function(buf)
		vim.api.nvim_set_current_buf(buf)
		local before = vim.api.nvim_list_bufs()
		vim.treesitter.start(buf, "nix")
		for i = 1, 10 do
			vim.v.errmsg = ""
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "{ home.file.\".bashrc\".text = ''echo " .. i .. "''; }" })
			vim.cmd("redraw")
			assert(
				vim.wait(100, function()
					return vim.deep_equal(vim.api.nvim_list_bufs(), before)
				end),
				"highlighter redraw leaked a temporary buffer"
			)
			equal(vim.v.errmsg, "", "highlighter redraw error")
		end
		local highlighter = assert(vim.treesitter.highlighter.active[buf], "highlighter did not start")
		assert(highlighter.redraw_count > 0, "test did not exercise highlighter redraw")
		vim.treesitter.stop(buf)
		vim.api.nvim_set_current_buf(original)
	end)
end)

local version = vim.version()
print(
	string.format(
		"hmts: %d passed, %d failed (Neovim %d.%d.%d)",
		passed,
		failed,
		version.major,
		version.minor,
		version.patch
	)
)
if next(metadata_only) then
	local languages = vim.tbl_keys(metadata_only)
	table.sort(languages)
	print("Query metadata only (optional parsers absent): " .. table.concat(languages, ", "))
end
assert(passed + failed > 0, "no tests selected")
assert(failed == 0, tostring(failed) .. " regression test(s) failed")
