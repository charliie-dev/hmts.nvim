local cases = {}
local samples = {
	lua = "local value = 1\nreturn value",
	bash = "echo regression",
	css = "body { color: red; }",
	fish = "echo regression",
	javascript = "const value = 1;",
	ssh_config = "Host example\n  User test",
	xml = "<fontconfig></fontconfig>",
	nginx = "access_log off;",
}
local function add(name, source, lang, extra)
	local case = { name = name, source = source, lang = lang }
	for key, value in pairs(extra or {}) do
		case[key] = value
	end
	cases[#cases + 1] = case
end
local function binding(path, lang)
	return "{ " .. path .. " = ''\n" .. samples[lang or "lua"] .. "\n''; }"
end
local function option(path, lang)
	add(path, binding(path, lang), lang)
	add("strict final component: " .. path, binding(path .. "Other", lang))
end

for _, prefix in ipairs({ "home.file", "xdg.configFile" }) do
	local parent, key = prefix:match("^(.-)%.(.*)$")
	for _, file in ipairs({
		{ "init.lua", "lua" },
		{ "script.sh", "bash" },
		{ "style.css", "css" },
		{ ".bashrc", "bash" },
		{ ".bash_profile", "bash" },
		{ ".profile", "bash" },
		{ "bashrc", "bash" },
		{ "PKGBUILD", "bash" },
		{ "script.bash", "bash" },
	}) do
		local filename, lang = unpack(file)
		local text = "''\n" .. samples[lang] .. "\n''"
		add(
			prefix .. " flat " .. filename,
			"{ " .. prefix .. '."' .. filename .. '".text = ' .. text .. "; }",
			lang,
			{ clean_child = true }
		)
		add(
			prefix .. " nested " .. filename,
			"{ " .. parent .. " = { " .. key .. ' = { "' .. filename .. '" = { text = ' .. text .. "; }; }; }; }",
			lang
		)
		add(
			prefix .. " filename in parent " .. filename,
			"{ " .. prefix .. '."' .. filename .. '" = { text = ' .. text .. "; }; }",
			lang
		)
		add(
			prefix .. " filename and text together " .. filename,
			"{ " .. prefix .. ' = { "' .. filename .. '".text = ' .. text .. "; }; }",
			lang
		)
		add(
			prefix .. " quoted components " .. filename,
			'{ "' .. parent .. '"."' .. key .. '"."subdir/' .. filename .. '"."text" = ' .. text .. "; }",
			lang
		)
	end
	for _, filename in ipairs({
		'"${name}.lua"',
		'"prefix-${name}.lua"',
		"${name}",
		'"${name}"',
		'""',
		'"file.unknown_hmts_extension"',
	}) do
		add(prefix .. " does not infer " .. filename, binding(prefix .. "." .. filename .. ".text", "lua"))
		add(
			prefix .. " nested does not infer " .. filename,
			"{ " .. prefix .. "." .. filename .. " = { text = ''return 1''; }; }"
		)
	end
	add(prefix .. " no extension", binding(prefix .. '."filename".text', "lua"))
	add(prefix .. " strict text", binding(prefix .. '."init.lua".textOther', "lua"))
	add(prefix .. " strict parent", binding(parent .. "Other." .. key .. '."init.lua".text', "lua"))
	add(prefix .. " strict collection", binding(prefix .. 'Other."init.lua".text', "lua"))
	add(prefix .. " no extra path components", binding(prefix .. '."init.lua".extra.text', "lua"))
	add(prefix .. " no let binding scope", "{ " .. prefix .. ".\"init.lua\" = let text = ''return 1''; in {}; }")
	add(prefix .. " no function body scope", "{ " .. prefix .. ".\"init.lua\" = ignored: { text = ''return 1''; }; }")
	add(
		prefix .. " no argument default scope",
		"{ " .. prefix .. " = ({ ignored ? { \"init.lua\".text = ''return 1''; } }: {}); }"
	)
end

for _, option_name in ipairs({ "initExtra", "logoutExtra", "profileExtra", "bashrcExtra" }) do
	option("programs.bash." .. option_name, "bash")
end
for _, option_name in ipairs({
	"completionInit",
	"envExtra",
	"initContent",
	"initExtra",
	"initExtraFirst",
	"initExtraBeforeCompInit",
	"loginExtra",
	"logoutExtra",
	"profileExtra",
}) do
	option("programs.zsh." .. option_name, "bash")
end
option('programs.zsh."oh-my-zsh".extraConfig', "bash")
for _, option_name in ipairs({ "shellInit", "interactiveShellInit", "loginShellInit" }) do
	option("programs.fish." .. option_name, "fish")
end
for _, collection in ipairs({ "functions", "shellAliases", "shellAbbrs" }) do
	add("fish " .. collection .. " string", binding("programs.fish." .. collection .. ".test", "fish"), "fish")
	option("programs.fish." .. collection .. ".test.body", "fish")
end
for _, browser in ipairs({ "firefox", "floorp", "librewolf", "thunderbird" }) do
	for _, setting in ipairs({ "userChrome", "userContent" }) do
		option("programs." .. browser .. ".profiles.default." .. setting, "css")
	end
end
option("security.polkit.extraConfig", "javascript")
option("programs.waybar.style", "css")
option("programs.wezterm.extraConfig", "lua")
add("nested Wezterm", "{ programs = { wezterm = { extraConfig = ''return 1''; }; }; }", "lua", { clean_child = true })
add("parenthesized Wezterm", "{ programs = ({ wezterm.extraConfig = ''return 1''; }); }", "lua", { clean_child = true })
add(
	"parenthesized nested filename",
	[[{ home = (({ file."probe.lua" = ({ text = ''return 1''; }); })); }]],
	"lua",
	{ clean_child = true }
)
add(
	"Wezterm interpolation keeps both fragments",
	[[{
  programs.wezterm.extraConfig = ''
    local before = 1
    ${placeholder}
    local after = 2
    return before + after
  '';
}]],
	"lua",
	{ clean_child = true, fragments = 2 }
)

for _, path in ipairs({
	"services.openssh.extraConfig",
	"programs.ssh.extraConfig",
	"boot.initrd.network.ssh.extraConfig",
}) do
	option(path, "ssh_config")
end
option("fonts.fontconfig.localConf", "xml")
option('fonts.fontconfig.configFile."test.conf".text', "xml")
add("nested fontconfig file", [[{ fonts.fontconfig.configFile."test.conf" = { text = ''<fontconfig/>''; }; }]], "xml")
for _, setting in ipairs({
	"config",
	"eventsConfig",
	"streamConfig",
	"prependConfig",
	"appendConfig",
	"httpConfig",
	"commonHttpConfig",
	"appendHttpConfig",
}) do
	option("services.nginx." .. setting, "nginx")
end
for _, path in ipairs({
	"services.nginx.upstreams.backend.extraConfig",
	'services.nginx.virtualHosts."example.test".extraConfig',
	'services.nginx.virtualHosts."example.test".locations."/".extraConfig',
	"services.nextcloud.nginx.extraConfig",
	'services.nextcloud.nginx.locations."/".extraConfig',
	"services.nginx.upstreams.${backend}.extraConfig",
	"services.nginx.virtualHosts.${host}.extraConfig",
	"services.nginx.virtualHosts.${host}.locations.${location}.extraConfig",
	'services.nginx.virtualHosts."${host}".extraConfig',
	"services.${service}.nginx.extraConfig",
	"services.${service}.nginx.locations.${location}.extraConfig",
}) do
	option(path, "nginx")
end
add(
	"nginx nested dynamic wildcard",
	[[{ services.nginx.virtualHosts.${host} = { locations.${location} = { extraConfig = ''access_log off;''; }; }; }]],
	"nginx"
)

for _, setting in ipairs({ "pre", "post" }) do
	option("programs.nixvim.plugins.example.luaConfig." .. setting, "lua")
	add(
		"nested nixvim " .. setting,
		"{ programs.nixvim.plugins.example = { luaConfig = { " .. setting .. " = ''return 1''; }; }; }",
		"lua"
	)
	add("dynamic nixvim " .. setting, binding("programs.nixvim.plugins.${name}.luaConfig." .. setting, "lua"), "lua")
end
for _, path in ipairs({
	"programs.nixvim.plugins.example.luaConfig",
	"programs.nixvim.plugins.example.luaConfig.middle",
	"programs.nixvim.plugins.example.luaConfig.beforepre",
	"programs.nixvim.plugins.example.extra.luaConfig.pre",
	"programs.nixvim.pluginsOther.example.luaConfig.pre",
	"programs.nixvimOther.plugins.example.luaConfig.pre",
	"programs.nixvim.plugins.example.luaConfigOther.pre",
	"programs.nixvim.luaConfig.pre",
	"programsOther.wezterm.extraConfig",
	"programs.weztermOther.extraConfig",
	"programs.wezterm.prefixextraConfig",
	"programs.wezterm.extra.extraConfig",
	"programs.bash.prefixinitExtra",
	"programs.zsh.prefixinitContent",
	"programs.fish.prefixshellInit",
	"programs.firefoxOther.profiles.default.userChrome",
	"services.nginx.virtualHosts.${host}.extraConfigOther",
	"services.nginx.virtualHosts.extra.${host}.extraConfig",
	'"programs${suffix}".wezterm.extraConfig',
	'programs."${name}".extraConfig',
	'programs."wez${name}term".extraConfig',
	'configFile."test.lua".text',
	'programs.example.configFile."test.lua".text',
}) do
	add("unsupported or similar path " .. path, binding(path, "lua"))
end
add("no unrelated let scope", [[{ programs = let wezterm.extraConfig = ''return 1''; in {}; }]])
add("no unrelated function scope", [[{ programs = ignored: { wezterm.extraConfig = ''return 1''; }; }]])
add("no unrelated argument default", [[{ programs = ({ ignored ? { wezterm.extraConfig = ''return 1''; } }: {}); }]])
add("ordinary root string", "''return 1''")
add("ordinary attribute", binding("unrelated", "lua"))
add(
	"unknown filename must not inherit the host Nix shebang",
	'#!/usr/bin/env nix-shell\n{ home.file."file.unknown_hmts_extension".text = "contents"; }'
)
add("malformed root", "{ broken =", nil, { malformed = true })
add("malformed filename", [[{ home.file.${}.text = ''return 1''; }]], nil, { malformed = true })

add("block comment annotation", [[{ arbitrary = /* lua */ ''return 1''; }]], "lua", { clean_child = true })
add(
	"line comment annotation",
	[[{ arbitrary =
# css
''body { color: red; }'';
}]],
	"css",
	{ clean_child = true }
)
add("direct shebang", "{ arbitrary = ''\n#!/bin/bash\necho regression\n''; }", "bash", { clean_child = true })
add("env shebang", "{ arbitrary = ''\n#!/usr/bin/env bash\necho regression\n''; }", "bash", { clean_child = true })
return cases
