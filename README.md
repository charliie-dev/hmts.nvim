# hmts.nvim

This neovim plugin allows (thanks to treesitter) highlighting languages contained in strings in various places of a Home
Manager configuration `nix` file.

## What it does

Often in a nix configuration, and in particular with home manager, you find yourself inlining files in arbitrary
languages as strings. This, by default, gets highlighted as a plain, boring string. This plugin uses treesitter queries
to inject the actual language used within the screen, enabling proper highlighting of the language within.

> [!Note]
> The default `nix` queries from the nvim-treesitter first-party plugin do come with a few injections, but only the
> trivial ones. Properly detecting more complex stuff requires some lua code, which is what is done in hmts.nvim.

Here's an example of the difference it can make:

| Default behavior                                                                                   | With hmts.nvim                                                                                    |
| -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| ![before](https://github.com/calops/hmts.nvim/assets/4097716/44ef5636-292e-4932-bcc7-8c6554fca86e) | ![after](https://github.com/calops/hmts.nvim/assets/4097716/16c6a094-8a01-4e6c-b09f-573bb074d8a0) |

## Requirements

- Neovim `0.9` or newer
- Have [treesitter](https://github.com/nvim-treesitter/nvim-treesitter) enabled

> [!Important]
> Make sure all the languages you embed are _actually installed in treesitter_, with `:TSInstall`. Don't be me, don't
> spend hours trying to figure out why your injections don't work when the parsers aren't even installed.

## Installation

This fork integrates the `combined-fixes` features and Neovim 0.12 compatibility on `main`.
Install `charliie-dev/hmts.nvim` with your favorite package manager.

**Example with `lazy.nvim`**:

```lua
{
    "charliie-dev/hmts.nvim",
    branch = "main",
}
```

Use `main` rather than `version = "*"` to receive these fixes; existing release tags predate them.
The original project is [calops/hmts.nvim](https://github.com/calops/hmts.nvim).

## Configuration

You're done already.

## Usage

### Automatic language detection

The following features work out-of-the-box without any user intervention.

#### From filename

When writing a file's content directly with `home.file` or `xdg.configFile`, we can infer the language from the
specified filename, if possible:

```nix
# Also works with `home.file.*.text`
xdg.configFile."myprogram/myScript.py".text = ''
    print("foo")
'';
```

Nested attribute sets and quoted attribute names work too:

```nix
home.file."config.lua" = {
    text = ''return { enabled = true }'';
};
```

Filename inference requires a literal filename. An interpolated name such as `home.file.${name}.text`
is not evaluated; use an explicit language comment for it.

#### From arbitrary program options

Some programs have options asking for code in specific languages. Some of them are implemented in this plugin to
automatically setup these arbitrary injections.

<details>
    <summary>Here's the full list of the currently implemented options.</summary>

- Bash (bash language)
  - `programs.bash.bashrcExtra`
  - `programs.bash.initExtra`
  - `programs.bash.logoutExtra`
  - `programs.bash.profileExtra`
- Fish (fish language)
  - `programs.fish.shellAliases.*`
  - `programs.fish.shellAbbrs.*`
  - `programs.fish.functions.*`
  - `programs.fish.functions.*.body`
  - `programs.fish.interactiveShellInit`
  - `programs.fish.loginShellInit`
  - `programs.fish.shellInit`
- Zsh (bash language)
  - `programs.zsh.completionInit`
  - `programs.zsh.envExtra`
  - `programs.zsh.initContent`
  - `programs.zsh.initExtraBeforeCompInit` (legacy)
  - `programs.zsh.initExtraFirst` (legacy)
  - `programs.zsh.initExtra` (legacy)
  - `programs.zsh.loginExtra`
  - `programs.zsh.logoutExtra`
  - `programs.zsh.profileExtra`
  - `programs.zsh.oh-my-zsh.extraConfig`
- Firefox and its forks (css language)
  - `programs.firefox.profiles.*.userChrome`
  - `programs.firefox.profiles.*.userContent`
  - `programs.floorp.profiles.*.userChrome`
  - `programs.floorp.profiles.*.userContent`
  - `programs.librewolf.profiles.*.userChrome`
  - `programs.librewolf.profiles.*.userContent`
  - `programs.thunderbird.profiles.*.userChrome`
  - `programs.thunderbird.profiles.*.userContent`
- Nixvim (lua language)
  - `programs.nixvim.plugins.*.luaConfig.pre`
  - `programs.nixvim.plugins.*.luaConfig.post`
- Wezterm (lua language)
  - `programs.wezterm.extraConfig`
- Polkit (javascript language)
  - `security.polkit.extraConfig`
- Waybar (css language)
  - `programs.waybar.style`
- SSH (ssh_config language)
  - `services.openssh.extraConfig`
  - `programs.ssh.extraConfig`
  - `boot.initrd.network.ssh.extraConfig`
- Fontconfig (xml language)
  - `fonts.fontconfig.localConf`
  - `fonts.fontconfig.configFile.*.text`
- Nginx (nginx language)
  - `services.nginx.config`
  - `services.nginx.eventsConfig`
  - `services.nginx.streamConfig`
  - `services.nginx.prependConfig`
  - `services.nginx.appendConfig`
  - `services.nginx.httpConfig`
  - `services.nginx.commonHttpConfig`
  - `services.nginx.appendHttpConfig`
  - `services.nginx.upstreams.*.extraConfig`
  - `services.nginx.virtualHosts.*.extraConfig`
  - `services.nginx.virtualHosts.*.locations.*.extraConfig`
  - `services.*.nginx.extraConfig`
  - `services.*.nginx.locations.*.extraConfig`

</details>

> [!Warning]
> These implementations are _not_ exhaustive and may eventually be broken if the program's options change. If that
> happens, please use [explicit annotations](#explicit-annotations) to set the injection.

Contributions to implement new programs or fix existing ones are welcome.

### Explicit annotations

#### From a shebang expression

For languages that support `#` comments, if you provide a shebang expression, the language will be inferred whenever
possible:

```nix
home.activation.neovim = lib.hm.dag.entryAfter ["linkGeneration"] ''
    #! /bin/bash
    echo "Syncing neovim plugins"
    PATH="$PATH:${pkgs.git}/bin" $DRY_RUN_CMD ${lib.getExe my.neovim} --headless "+Lazy! restore" +qa
'';
```

#### From a preceding comment

For all the cases not handled by the other features, you can specify the language yourself with a comment right before
the string that should be injected:

```nix
my_lua_script = /* lua */ ''
    require("foo")
    return {
        bar = foo.bar
    }
'';

my_python_script =
    # python
    ''
    import foo
    print(foo.bar)
    '';
```

### Query behavior and limits

`#hmts-path?` matches a suffix of the local attribute path. Each regex must match a complete
attribute name. A `.*` segment also accepts quoted or bare interpolated attributes, for example
`services.nginx.virtualHosts.${host}.extraConfig`. It does not evaluate the interpolation.
Both custom handlers accept a single capture node or a capture list. For a list they use the last
node, matching Neovim's legacy single-node behavior; absent or invalid captures are ignored.

Queries see local syntax, not evaluated Nix values. They cannot recover prefixes from imported
modules, evaluate arbitrary `lib.mkMerge`/`lib.mkOrder` wrappers, or infer every option named
`configFile`. Program-option queries expect a direct string expression. Use explicit comments
for these cases and for complex shebangs containing Nix interpolations.

String fragments are combined for injection and Nix interpolation expressions are excluded.
The remaining fragments may not form valid code in the embedded language; hmts cannot predict
the generated text. In particular, interpolation inside Lua quotes can still affect highlighting.

## FAQ

> Don't I need to...

No. No, you don't need to call a `setup()` function. But there's still one (that does nothing) if you really feel
compelled to. It won't break anything.

## Contribute

Very few programs are handled right now, but I welcome any addition. Just look through
[the injections file](./queries/nix/injections.scm) and copy what's already there. It should be pretty straightforward
for most things. If it isn't, don't hesitate to open an issue.

### Tests

Run the headless regression suite without loading your Neovim configuration:

```sh
make test-parsers
make test
```

`test-parsers` requires `curl`, `tar`, and a C compiler. It builds pinned Nix, Lua, Bash, and CSS
parsers under the ignored `tests/.deps` directory, with parser ABIs compatible with Neovim 0.9.
It does not modify installed plugins or parsers. Use `make test-parsers-all` instead to build all
nine parsers and verify every language in the regression fixtures without metadata-only fallbacks.

To use existing parsers or test another Neovim release:

```sh
make test PARSER_DIR=/path/to/site/parser NVIM=/path/to/nvim
HMTS_TEST_FILTER='capture array' make test
```

The tests load the shipped query and registered handlers, use real Nix nodes, and assert
injected language trees for available parsers. Nix, Lua, Bash, and CSS parsers are required;
additional Fish, JavaScript, SSH, XML, and nginx parsers enable child-tree checks for those
languages. Missing optional parsers are reported; their Nix query metadata is still checked.

Run `make lint` with StyLua, ShellCheck, Prettier, and markdownlint-cli2 installed to check code
and documentation formatting.

See [the upstream integration record](docs/upstream-integration.md) for the source revisions
and disposition of each open upstream issue and PR.

## TODO

- [x] Better description in the readme
- [ ] Screenshots in the readme
- [ ] Benchmark the performance impact and see if the queries can be optimized
- [ ] Find a better way to handle nix nodes among string fragments in shebang scripts
- [ ] Check the stuff that's already done on the to-do list
