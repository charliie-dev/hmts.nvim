# Upstream integration, 2026-09-05

Both repositories were checked live with paginated GitHub API requests, including every open
issue/PR conversation, PR review, inline review comment, commit list, and diff. The fork had
no open issues or PRs (issues disabled); upstream had nine issues and seven PRs. This is a
snapshot, not a claim that upstream has merged or closed these items.

## Source history

- Fork and upstream `main`: `a32cd413f7d0a69d7f3d279c631f20cb117c8d30`.
- Fork `combined-fixes`: `15afe9503a2884395f00d88ea697c88aadee8619`.
- The seven `combined-fixes` commits are retained in `main` history. The last commit's
  userdata-only guard is superseded: it rejected valid Neovim 0.12 capture arrays.
- The separate fork branch `fix/nil-filename-guard` at
  `c9ce5336886c07cc1b8b5b6bf93f29aadb6dcd64` duplicates the retained nil-filename fix.

## Open pull requests

All references below are to `calops/hmts.nvim`.

| PR                                                 | Source head                                | Disposition                                                                                                                                                                              |
| -------------------------------------------------- | ------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [#40](https://github.com/calops/hmts.nvim/pull/40) | `30f3622155ae2974056b581221b98163a59dddcc` | Adapted shared capture normalization, credited to Matteo Bigoi. Single nodes and lists are supported; the last list node preserves legacy semantics. Invalid/empty captures are ignored. |
| [#38](https://github.com/calops/hmts.nvim/pull/38) | `c3014b514ccb8f1975828b8f5a009ef93f9b4ced` | Overlapping alternative, not stacked. Its first-node selection differs from the legacy last-node behavior.                                                                               |
| [#35](https://github.com/calops/hmts.nvim/pull/35) | `e2036b98f4e16052037b428be128f6975e3ecab6` | Retained through `3cefd84675e9797c1c3a2e91866c451af98dd4ff`; filename inference still checks for nil before calling `vim.filetype.match`.                                                |
| [#33](https://github.com/calops/hmts.nvim/pull/33) | `a99ffac64af87870269fcc83a64fd31a925fa249` | Both fontconfig XML additions retained through `35f87b773b58b938d21a5140e93ae9195f40efa2` and `f22879d3cfcaccf3ec4b66f59f370b9f25aef1f3`.                                                |
| [#32](https://github.com/calops/hmts.nvim/pull/32) | `abccdc966a9dbf0bef25e0d182385aea9751765d` | All three SSH rules retained through `be0d9a0c45f136ac923dd70daebca1690639940f`. The suggested raw Lua-pattern rewrite was not adopted; it loses nested-path handling.                   |
| [#31](https://github.com/calops/hmts.nvim/pull/31) | `c6dab7391b1ab956ccd934eb911bff46336b27b2` | All seven nginx query patterns retained through `5c5148fc9d1ccc2af82cb0993033f29e18bdeac6`. No rejected review rewrite was applied.                                                      |
| [#30](https://github.com/calops/hmts.nvim/pull/30) | `c03a42396e88cdc07897039c1dbfb39bc7b4cf92` | Firefox-family `userChrome`/`userContent` retained through `7a9109b65520634cc0824fd9dbc0aaed847339f4`.                                                                                   |

## Open issues

| Issue                                                | Disposition                                                                                                                                                                                          |
| ---------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [#39](https://github.com/calops/hmts.nvim/issues/39) | Fixed capture-array handling in both registered handlers. Tests require actual injection, not merely absence of errors.                                                                              |
| [#36](https://github.com/calops/hmts.nvim/issues/36) | Separately fixed bare and quoted interpolation in wildcard attribute segments. Dynamic segments keep their position and cannot stand in for fixed option names; dynamic filenames are not evaluated. |
| [#34](https://github.com/calops/hmts.nvim/issues/34) | Deferred generic `**.configFile` inference. Options with this name need not contain inline content or a recoverable filename. Explicit fontconfig XML rules remain.                                  |
| [#27](https://github.com/calops/hmts.nvim/issues/27) | Separately added the proposed full `programs.nixvim.plugins.*.luaConfig.(pre\|post)` path. Prefixes imported from another file and broad `luaConfig` suffix matching remain unsupported.             |
| [#24](https://github.com/calops/hmts.nvim/issues/24) | No stale workaround added. The linked Neovim `TSNode:field()` bug was fixed upstream by `55b165ac15a7528a3c679d928b1edf9d701f850b`, distinct from capture arrays.                                    |
| [#22](https://github.com/calops/hmts.nvim/issues/22) | Injection boundaries are regression-tested. No speculative global commentstring change; hmts does not set that option. Editor comment behavior is checked separately where supported.                |
| [#17](https://github.com/calops/hmts.nvim/issues/17) | Regex compilation is now cached across calls instead of recreating the cache per lookup. This does not establish that the reported typing lag is resolved; the issue supplies no reproducer.         |
| [#15](https://github.com/calops/hmts.nvim/issues/15) | Combined fragments and excluded Nix interpolation ranges are preserved. Quoted Lua interpolation may still leave invalid embedded Lua; generated Nix values cannot be inferred.                      |
| [#12](https://github.com/calops/hmts.nvim/issues/12) | Complex interpolated shebangs remain unsupported. Plain executable paths and `/usr/bin/env` shebangs retain regression coverage; explicit language comments are the fallback.                        |

Zsh `initContent` and oh-my-zsh were already inherited from upstream #26/#28; no duplicate
rules were added. The README's incorrect `programs.bash` Zsh examples are corrected, and the
legacy `initExtra`, `initExtraFirst`, and `initExtraBeforeCompInit` spellings are supported
alongside `initContent`.

## Verification

`make test-parsers-all` built all nine pinned parsers from generated C sources. The final
suite used actual Nix nodes, the shipped registration/query path, and real parsed children
for Lua, Bash, CSS, Fish, JavaScript, SSH, XML, and nginx.

| Neovim | Result               |
| ------ | -------------------- |
| 0.9.5  | 343 passed, 0 failed |
| 0.10.4 | 343 passed, 0 failed |
| 0.11.6 | 343 passed, 0 failed |
| 0.12.5 | 343 passed, 0 failed |

The 0.9–0.11 binaries were official Neovim releases with verified published checksums;
0.12.5 was the installed runtime. The test command was `make test` with `NVIM` and
`PARSER_DIR` overrides for each binary and the complete parser directory. `make lint`
passed StyLua, ShellCheck, Prettier, and markdownlint-cli2 checks.

The capture-array and nested-filename tests were observed failing before their fixes.
Independent verification also found parenthesized-attribute-set and regex-alternation
regressions; both received failing regression tests before correction. String-source
shell injection and common shell dotfiles are covered on legacy versions, and unknown
filenames cannot inherit a language from the host Nix buffer's shebang. Pre-0.11 filename
callbacks that require a buffer receive a temporary empty scratch buffer; cleanup is tested
on success, callback failure, and actual highlighter edit/redraw cycles. When redraw textlock
prevents immediate deletion, cleanup runs on the next event-loop turn. Modern Neovim uses
filename-only detection.

Additional read-and-run checks exercised quantified captures, 288 incremental insert/delete
steps, combined regions, and actual `gcc` operations inside Lua and outside in Nix on 0.12.5.
The latter used the runtime-matched Lua parser for built-in highlight queries and left the
buffer's `commentstring` unchanged. A final independent check passed all 343 tests on each
version and exercised 25 user turns / 35 redraws per version, including redraw bursts.
Legacy scratch buffers returned to the baseline count after every event-loop turn; source,
current buffer/window, and an unrelated buffer were preserved. No user configuration or
installed plugin was modified.

A query-only timing check used 300 valid flat Home Manager Lua injections, one warm-up, and
11 measured iterations on 0.12.5. The median was 57.787 ms at the capture-only fix `4b6a284`
and 49.615 ms at `4dfc61b` after the path changes. This is a local microbenchmark, not evidence that
upstream #17's unprovided typing workload is fixed.

Configurations pinned to `combined-fixes` must switch to `main` separately; integrating this
fork does not update an installed Neovim plugin or its consumer lockfile.
