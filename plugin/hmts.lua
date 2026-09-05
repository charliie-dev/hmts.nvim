--- Implement the hmts-path? predicate and hmts-inject! directive.

local compiled_regexes = setmetatable({}, {
	__index = function(cache, pattern)
		local magic_prefixes = { ["\\v"] = true, ["\\m"] = true, ["\\M"] = true, ["\\V"] = true }
		local expression = magic_prefixes[pattern:sub(1, 2)] and pattern or "\\v" .. pattern
		local regex = vim.regex("\\m^\\%(" .. expression .. "\\m\\)$")
		rawset(cache, pattern, regex)
		return regex
	end,
})

---@param pattern string
---@param text string
---@return boolean
local function regex_match(pattern, text)
	return compiled_regexes[pattern]:match_str(text) ~= nil
end

local is_list = vim.islist or vim.tbl_islist

--- Resolve capture arrays using the last node, as in Neovim's legacy single-node mode.
---@param captured TSNode|TSNode[]|nil
---@return TSNode|nil
local function resolve_node(captured)
	if is_list(captured) then
		captured = captured[#captured]
	end
	if type(captured) == "userdata" and captured.parent then
		return captured
	end
end

--- Return only literal attribute names; interpolations cannot be evaluated by Tree-sitter.
---@param node TSNode
---@param source integer|string
---@return string|nil
local function get_text_from_path_node(node, source)
	if node:type() == "identifier" then
		return vim.treesitter.get_node_text(node, source)
	elseif node:type() == "string_expression" then
		local fragments = {}
		for child in node:iter_children() do
			if child:named() then
				if child:type() ~= "string_fragment" then
					return nil
				end
				table.insert(fragments, vim.treesitter.get_node_text(child, source))
			end
		end
		return table.concat(fragments)
	end
end

--- Collect only direct attribute-set parents, not bindings inside let expressions or functions.
---@param path_node TSNode
---@return TSNode[]
local function get_path_nodes(path_node)
	local path = {}
	if path_node:type() ~= "attrpath" then
		return path
	end
	local binding = path_node:parent()
	while binding and binding:type() == "binding" do
		local attrpath = binding:field("attrpath")[1]
		if not attrpath then
			return {}
		end
		local attrs = attrpath:field("attr")
		for i = #attrs, 1, -1 do
			table.insert(path, 1, attrs[i])
		end
		local binding_set = binding:parent()
		local expression = binding_set and binding_set:parent()
		if
			not expression
			or (expression:type() ~= "attrset_expression" and expression:type() ~= "rec_attrset_expression")
		then
			break
		end
		binding = expression:parent()
		while binding and binding:type() == "parenthesized_expression" do
			binding = binding:parent()
		end
	end
	return path
end

--- Match a suffix of the attribute path, with each regex matching a complete segment.
---@param match table<integer, TSNode|TSNode[]>
---@param _ integer
---@param source integer|string
---@param predicate (string|integer)[]
---@return boolean
local function hmts_path_handler(match, _, source, predicate)
	local capture = resolve_node(match[predicate[2]])
	if not capture then
		return false
	end
	local path = get_path_nodes(capture)
	local count = #predicate - 2
	if count == 0 or #path < count then
		return false
	end
	for i = 1, count do
		local node = path[#path - count + i]
		local pattern = predicate[i + 2]
		local text = get_text_from_path_node(node, source)
		if text then
			if not regex_match(pattern, text) then
				return false
			end
		elseif pattern ~= ".*" or (node:type() ~= "interpolation" and node:type() ~= "string_expression") then
			return false
		end
	end
	return true
end

---@param filename string
---@return string|nil
local function match_filename(filename)
	local alias = vim.filetype.match({ filename = filename })
	if alias or vim.fn.has("nvim-0.11") == 1 then
		return alias
	end
	-- Legacy detectors require a buffer. An empty scratch buffer avoids reading host Nix content.
	local buffer = vim.api.nvim_create_buf(false, true)
	local ok, fallback = pcall(vim.filetype.match, { filename = filename, buf = buffer })
	if not pcall(vim.api.nvim_buf_delete, buffer, { force = true }) then
		-- Highlighter redraws hold textlock; delete the scratch buffer on the next event-loop turn.
		vim.schedule(function()
			if vim.api.nvim_buf_is_valid(buffer) then
				vim.api.nvim_buf_delete(buffer, { force = true })
			end
		end)
	end
	if ok then
		return fallback
	end
end

--- Infer the filename from the attribute immediately before text, including nested attribute sets.
---@param match table<integer, TSNode|TSNode[]>
---@param _ integer
---@param source integer|string
---@param predicate (string|integer)[]
---@param metadata table<string, string>
local function hmts_inject_handler(match, _, source, predicate, metadata)
	local capture = resolve_node(match[predicate[2]])
	if not capture then
		return
	end
	local path = get_path_nodes(capture)
	if #path < 2 or get_text_from_path_node(path[#path], source) ~= "text" then
		return
	end
	local filename = get_text_from_path_node(path[#path - 1], source)
	if not filename or filename == "" then
		return
	end
	local alias = match_filename(filename)
	if alias then
		metadata["injection.language"] = vim.treesitter.language.get_lang(alias)
	end
end

local opts = vim.fn.has("nvim-0.10") == 1 and { force = true, all = true } or true
vim.treesitter.query.add_predicate("hmts-path?", hmts_path_handler, opts)
vim.treesitter.query.add_directive("hmts-inject!", hmts_inject_handler, opts)
