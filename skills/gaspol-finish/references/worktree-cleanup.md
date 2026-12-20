# Worktree cleanup checks

Runs every time a ticket branch's commits reach an integration branch: `main`,
a staging branch, or whatever branch the project ships through. That includes
a push or cherry-pick done outside this skill. Worktrees left behind pile up
(dozens of finished ones, each with its own `node_modules`), and nobody can
tell later which ones are safe to delete.

Copy the ledger out first (see gaspol-worktree). Then, per worktree, all four
must hold:

```bash
git fetch origin <target> -q
H=$(git -C <wt> rev-parse HEAD)
git cherry origin/<target> $H | grep -c '^+'        # 0 = every commit is in target,
                                                    # cherry-picked ones included
git -C <wt> status --porcelain | wc -l              # 0 = nothing uncommitted
lsof -d cwd 2>/dev/null | grep -F "<wt>"            # empty = no process runs inside
git -C <wt> status --porcelain --ignored --untracked-files=all -- .gaspol/brainstorm .gaspol/tasks | grep '^!!'   # empty = no unsaved session files
```

`--untracked-files=all` is required: without it git collapses a fully ignored directory to one line, `!! .gaspol/`, which names no file and also fires for the ledger and budget files that are not at risk.


`git status --porcelain` does not show gitignored files, so a brainstorm
session or task briefs would be erased silently. No `.gaspol/` dir at all:
grep prints nothing, which counts as clean.

All four clean -> `git worktree remove <wt>` then `git worktree prune`.
Keep the branch; removing the folder is the cleanup, deleting refs is not
asked for. Any check fails -> leave that worktree, report it with the reason
(N commits not in target / N uncommitted files / process running / files at
risk). Never `--force`.

Files at risk (fourth check): list them by path and ask with AskUserQuestion:
`[Salin ke main tree lalu hapus worktree]` / `[Biarkan worktree]`. No answer ->
the worktree stays.

When finishing one ticket, also run the same check over `git worktree list`
and report the other worktrees that are now safe to remove. Remove them only
if the user agrees.
