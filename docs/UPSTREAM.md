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

## Files that differ on purpose

Keep these changes when a merge touches them:

- `install.sh`, `install.ps1` and `tests/docs/oneline` name this repository, and the installers say when it has no
  release.
- `./install.sh build update` moves `third_party/tls-client` to the commit it pulled, says so when that is an older one,
  and stops before changing anything on a diverged branch or local changes (`tests/buildtime/update.sh`).
- The install, server and MCP docs, `docs/WINDOWS.md`, `packaging/MAC.md`, the website's install tabs and
  `apps/web/lib/site.ts` point at this fork, and label the npm package, the Docker image and the one-click installs
  as the original's. So do the READMEs in `packaging/npm/blood-browser` and `packaging/mcp`.
- The MCP docs and the website's MCP example register the built program with Codex and `--profile chrome`, and say
  that other clients run the same command. The plugin files (`packaging/claude-plugin`, `.claude-plugin`) are the
  original's, unchanged and not linked from the docs.
- `compose.yaml` runs the image built here, not the original's. The update checks (`pkg/app/update_notice.blood`,
  `packaging/windows/update.ps1`) ask for this repository's releases.
- The Dockerfiles copy every licence text, and `.dockerignore` lets them in. The image labels name this fork.
- `THIRD-PARTY.md` credits what the profiles and Web Audio code take from others.
- CI and PR tests run on `ubuntu-24.04` instead of the `jog-*` runners, CodeQL checks out the submodule, and
  `.github/CODEOWNERS` names this fork's owner. Jobs that publish stay limited to `context-dot-dev/blood-browser`.
  The Programs, Release archive and Docker test jobs, which anyone can start by hand, take a `jog-*` runner only
  there and GitHub's elsewhere. The Jog access check (`jog-access.yml`), whose answer nothing read, is gone, with
  the permissions it needed. `tools/upstream/runners_test.py` fails on a job a fork can start that names a `jog-*`
  runner.

## Keep merges small

- Put new code in new files. In a file of the original project, add only the call to it.
- Don't reformat, rename or move the original project's code.
- Change a generated file through its generator.
- Merge often: the conflicts of a merge are only met once.
- Without a profile, the browser behaves as the original does. Offer fixes that aren't about profiles upstream.
