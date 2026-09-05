;; extends

; home.file.*.text
(binding
  attrpath: (_) @_path (#hmts-path? @_path "home" "file" ".*" "text")
  expression: (_ (string_fragment) @injection.content)
  (#hmts-inject! @_path)
  (#set! injection.combined)
)

; xdg.configFile.*.text
(binding
  attrpath: (_) @_path (#hmts-path? @_path "xdg" "configFile" ".*" "text")
  expression: (_ (string_fragment) @injection.content)
  (#hmts-inject! @_path)
  (#set! injection.combined)
)

; Strings with shebang expressions:
;   ''
;   #! /bin/lang
;   ''
(
  (indented_string_expression
    (string_fragment) @injection.language (#lua-match? @injection.language "^%s*#!")
  ) @injection.content
  (#gsub! @injection.language ".*#!.*env (%S+).*" "%1")
  (#gsub! @injection.language ".*#!%s*%S*/(%S+).*" "%1")
  (#set! injection.include-children)
  (#set! injection.combined)
)

; Explicit annotations in comments:
;   /* lang */ ''script''
; or:
;   # lang
;   ''script''
((comment) @injection.language
  .
  (_ (string_fragment) @injection.content)
  (#gsub! @injection.language "[/*#%s]" "")
  (#set! injection.combined)
)

; Fish
(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "fish" "((interactive|login)S|s)hellInit$")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "fish")
  (#set! injection.combined)
)

(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "fish" "(shellAliases|shellAbbrs|functions)" ".*" "body")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "fish")
  (#set! injection.combined)
)

(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "fish" "(shellAliases|shellAbbrs|functions)" ".*")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "fish")
  (#set! injection.combined)
)

; Bash
(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "bash" "(init|logout|profile|bashrc)Extra$")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "bash")
  (#set! injection.combined)
)

; Zsh
(binding
  attrpath: (_) @_path
  (#hmts-path? @_path "programs" "zsh" "(completionInit|envExtra|initContent|initExtra(BeforeCompInit|First)?|loginExtra|logoutExtra|profileExtra)$")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "bash")
  (#set! injection.combined)
)

; oh-my-zsh
(binding
  attrpath: (_) @_path
  (#hmts-path? @_path "programs" "zsh" "oh-my-zsh" "extraConfig$")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "bash")
  (#set! injection.combined)
)

; Firefox and its forks
(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "(firefox|floorp|librewolf|thunderbird)" "profiles" ".*" "userC(hrome|ontent)")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "css")
  (#set! injection.combined)
)

; Polkit
(binding
  attrpath: (_) @_path (#hmts-path? @_path "security" "polkit" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "javascript")
  (#set! injection.combined)
)

; Nixvim
(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "nixvim" "plugins" ".*" "luaConfig" "(pre|post)")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "lua")
  (#set! injection.combined)
)

; Wezterm
(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "wezterm" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "lua")
  (#set! injection.combined)
)

; Waybar
(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "waybar" "style")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "css")
  (#set! injection.combined)
)

; SSH
; https://search.nixos.org/options?query=ssh.extraConfig
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" "openssh" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "ssh_config")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "programs" "ssh" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "ssh_config")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "boot" "initrd" "network" "ssh" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "ssh_config")
  (#set! injection.combined)
)

; Fontconfig
(binding
  attrpath: (_) @_path (#hmts-path? @_path "fonts" "fontconfig" "localConf")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "xml")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "fonts" "fontconfig" "configFile" ".*" "text")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "xml")
  (#set! injection.combined)
)

; Nginx
; https://search.nixos.org/options?query=services.nginx.%20config
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" "nginx" "((events|stream|(prep|app)end)C|c)onfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "nginx")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" "nginx" "((append|common)H|h)ttpConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "nginx")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" "nginx" "upstreams" ".*" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "nginx")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" "nginx" "virtualHosts" ".*" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "nginx")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" "nginx" "virtualHosts" ".*" "locations" ".*" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "nginx")
  (#set! injection.combined)
)
; https://search.nixos.org/options?query=services.%20nginx.%20config
; https://github.com/search?q=repo%3ANixOS%2Fnixpkgs%20nginx%2Fvhost-options.nix&type=code
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" ".*" "nginx" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "nginx")
  (#set! injection.combined)
)
(binding
  attrpath: (_) @_path (#hmts-path? @_path "services" ".*" "nginx" "locations" ".*" "extraConfig")
  expression: (_ (string_fragment) @injection.content)
  (#set! injection.language "nginx")
  (#set! injection.combined)
)
