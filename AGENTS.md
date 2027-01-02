<!-- xerj:begin (written to AGENTS.md by `xerj init`; `xerj init --notes --remove` deletes it) -->
## Code search: XERJ

A request may already come with the lines XERJ found for it in this project's files (`N: text` is line N): answer from them, and open or search only what they do not show. `rg` and `grep` results come with the code around the best matches.

With no such lines, start with `xerj search --prefix dotfiles "<2-4 keywords>"` (the matching code, by `path:line`) or `xerj def --prefix dotfiles <symbol>` (a definition); an exact string: `xerj rg <pattern> .`.
MCP: `xerj_search` `{query: "<2-4 keywords>", prefix: "dotfiles"}`, `xerj_def` `{symbol, prefix: "dotfiles"}`. Stale or new code: `xerj autoindex . --prefix dotfiles`.
<!-- xerj:end -->

## Reference coding: XERJ

Before writing non-trivial code against an unfamiliar API or mechanism, retrieve how peer
projects solved it: `xerj code dotfiles-provisioning "<what you need>"` (chezmoi, mathiasbynens/dotfiles)
or `xerj code zsh-shell-tooling "<what you need>"` (zinit, oh-my-tmux). Narrow with
`xerj search --prefix ref-chezmoi|ref-mathiasbynens|ref-zinit|ref-oh-my-tmux "<keywords>"`.
Cite `repo/file:line`, check the licence before copying (oh-my-tmux is MIT/UNKNOWN: approach-only),
and say so if retrieval returns nothing relevant. Corpus pins and details: `~/xerj-references/REFERENCE-CORPORA.md`.

