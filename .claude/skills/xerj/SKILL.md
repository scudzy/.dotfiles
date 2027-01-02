---
name: xerj
description: Search this machine's indexed code and docs. `xerj search` or MCP `xerj_search` ranks passages, `xerj def` or `xerj_def` finds a definition, `xerj rg` is grep with the code around the matches. Also how to index.
---
<!-- xerj-init-version: 16 sha256:52a818cc828297fa -->

# XERJ: local code search

When a request already comes with XERJ's lines from the files (`N: text` is line N), answer from them; look up only what they do not show.

- `xerj search "<2-4 keywords>"` (MCP `xerj_search` `{query, prefix?}`): ranked passages in LeanT wire by default (`ok path:line : kind` + 1-space verbatim lines, `in <dir>/` prefix factoring). Pass `format: "leant"` (CLI `--leant`) for locators only, or `--text` for legacy prose.
- `xerj def <symbol>` (MCP `xerj_def` `{symbol, prefix?}`): where a symbol is defined in LeanT wire (`path:line` and verbatim declaration; `--leant` for locators only).
- `xerj rg <pattern> .`: rg with ranked output and the code around the best matches.

Use words the code would use: keywords always count, meaning only over an index that a trained model embedded. A passage is the actual code at that path; cite its `path:line`.

- Index once: `xerj autoindex <folder> --prefix <name>` (a re-run is incremental). Pass it as `prefix` (shell: the same `--prefix <name>`); else the default `ax` prefix.
- A stale-index note, or a miss on code written after indexing: run the autoindex line again.
- Find an installed skill by task: `xerj autoindex --skills` once, then `xerj search --prefix skills "<what you want to do>"`.
