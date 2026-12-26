# Keeping up with the original project

This is a fork of [context-dot-dev/blood-browser](https://github.com/context-dot-dev/blood-browser). It adds
connection profiles ([PROFILES.md](PROFILES.md)) and what pages find in a browser that has one.

## Bring in new commits

```sh
tools/upstream/sync.sh --check   # what is new, and what conflicts
tools/upstream/sync.sh           # fetch, merge, regenerate, commit
```

When it stops at a conflict, resolve the files it names, `git add` them, and run
`tools/upstream/sync.sh --continue`. Files made by `tools/idl/gen.py` and `tools/profiles/generate.sh` are written
again from the merged sources, so never resolve those by hand.

The browser parser stays in `pkg/html`, but its package and namespace are
`webhtml` so it can coexist with Blood's `html` dependency. The sync script
runs `python3 tools/upstream/rename_html.py` after resolving conflicts to
rename references brought in by the original project. The encoding and entity
table generators already emit the `webhtml` namespace.

This fork pins Blood 0.0.23, newer than the original project's 0.0.21. Keep
`workspace.blood` and the matching installer digest in `install.sh` together
until the original catches up. If a merge changes dependencies, run
`blood pkg update` and `blood pkg fetch` with the pinned compiler.

Then check the result:

```sh
./install.sh build --prefix out
node tests/smoke/smoke.mjs out/bin/blood-browser --js
blood test --all-reaching
```

New browser versions come from another place: `tools/profiles/update.sh`, described in
[PROFILES.md](PROFILES.md#update-the-profiles).

## Keep merges small

- Put new code in new files. In a file of the original project, add only the call to it.
- Don't reformat, rename or move the original project's code.
- Change a generated file through its generator.
- Merge often: the conflicts of a merge are only met once.
- Without a profile, the browser behaves as the original does. Offer fixes that aren't about profiles upstream.
