# Architecture Decision Records

The design of wtbs, recorded so it doesn't have to be re-derived.

| ADR | Decision |
|---|---|
| [0001](0001-technology-blind-core.md) | The core is technology-blind (mechanism, not policy) |
| [0002](0002-straps-are-self-contained-directories.md) | Straps are self-contained directories, not config fragments |
| [0003](0003-ports-are-a-strap.md) | Ports are a strap (auto-ports), not a core feature |
| [0004](0004-one-directional-attachment.md) | One-directional attachment: the boot attaches to the project, never vice versa |
| [0005](0005-strap-resource-shapes.md) | Strap resource shapes (per-worktree / process / singleton) and the steal-guard posture |
| [0006](0006-rename-to-wtbs.md) | Rename worktree-bootstrap to wtbs; full-length directory naming |
| [0007](0007-env-writing-is-strap-responsibility.md) | Env writing is strap responsibility — the core only copies; publish on activation |
| [0008](0008-copy-is-a-git-aware-residue-mirror.md) | Copy is a git-aware residue mirror with yml + .wtbsignore exclusions |
| [0009](0009-destructive-op-guards-and-danger-scan.md) | Destructive-op guards and the danger scan; sandboxed test execution |
| [0010](0010-runtime-strap-activation.md) | Runtime strap activation uses per-branch state |
| [0011](0011-worktree-list-and-numeric-targets.md) | Git-backed worktree listing and temporary numeric targets |

New decisions get the next number, `Accepted` status, and the same
Context / Decision / Consequences shape. Superseded decisions are marked,
not deleted.
