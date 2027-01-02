<!-- xerj:begin (written to CLAUDE.md by `xerj init`; `xerj init --notes --remove` deletes it) -->
## Code search: XERJ

A request may already come with the lines XERJ found for it in this project's files (`N: text` is line N): answer from them, and open or search only what they do not show. `rg` and `grep` results come with the code around the best matches.

With no such lines, start with `xerj search --prefix dotfiles "<2-4 keywords>"` (the matching code, by `path:line`) or `xerj def --prefix dotfiles <symbol>` (a definition); an exact string: `xerj rg <pattern> .`.
MCP: `xerj_search` `{query: "<2-4 keywords>", prefix: "dotfiles"}`, `xerj_def` `{symbol, prefix: "dotfiles"}`. Stale or new code: `xerj autoindex . --prefix dotfiles`.
<!-- xerj:end -->
