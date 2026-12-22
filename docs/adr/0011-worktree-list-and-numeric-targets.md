# ADR-0011: Git-backed worktree listing and temporary numeric targets

## Status

Accepted (v0.6)

## Context

Branch names and full paths are inconvenient worktree references, especially
when an agent operates several worktrees from the main repository. The CLI has
no project-scoped listing that lets the operator discover a shorter reference.

A persistent numeric identifier would need a new ownership and allocation
model. It would also need rules for worktrees created outside wtbs. Git already
owns the set of registered worktrees.

## Decision

Add `wtbs list` to show the main worktree and every linked worktree from
`git worktree list --porcelain`.

- The main worktree has the `main` label and no numeric target.
- Linked worktrees receive `@1`, `@2`, and so on in deterministic branch/path
  order. Listing and target resolution use the same order.
- `exec`, the exec shorthand, and `destroy` accept `@N` in addition to existing
  branch and path targets. One shared resolver implements all target forms.
- The `@` prefix distinguishes an index from a numeric branch name.
- Invalid indexes fail before command execution, lifecycle hooks, or deletion.
- Indexes are computed from current Git records on each invocation. No index
  is persisted in the wtbs registry or another state file.

This instantiates **use the platform's machinery**: Git supplies the worktree
records and wtbs adds a reference syntax without duplicating ownership.

## Consequences

- Operators can discover worktrees and use short targets in every command that
  previously accepted a branch or path.
- Custom-directory, manually created, and detached worktrees appear without a
  parallel registration step.
- Numeric branch names keep their existing meaning.
- The main worktree cannot become a numeric destroy target.
- Indexes are temporary references, not stable identities. Creating or removing
  a worktree can renumber later entries. Operators must run `wtbs list` again
  after the worktree set changes.
- `destroy @N --dry-run` shows the resolved path and branch before a real
  destroy. Existing destructive-operation guards remain unchanged.
