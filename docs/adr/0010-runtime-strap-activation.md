# ADR-0010: Runtime strap activation uses per-branch state

## Status

Accepted (v0.6)

## Context

Project config activates the same straps for every new worktree. That makes an
expensive or external resource mandatory even when only one worktree needs it.
A project can maintain a second config, but that duplicates policy and makes
destroy depend on the operator selecting the same config again.

The required operation is local to one existing worktree: activate a named
strap, provision its resource, and guarantee the same strap participates in
later cleanup.

## Decision

Add `wtbs strap add <name-or-parameterized-ref>` for execution inside a
worktree.

- Runtime activation uses the existing strap name resolution and optional
  argument interface. It does not add a technology-specific command or schema.
- The command runs only the added strap's `create` lifecycle, followed by the
  project env strap. Other strap lifecycles and project hooks do not rerun.
- Successful creates append an indexed `wtbs.strap.N` entry to the existing
  per-branch state file. Failed creates do not persist activation.
- Configured entries remain first. Runtime entries follow in activation order.
  A configured bare name shadows a matching runtime entry, so moving a runtime
  strap into project config does not run its lifecycle twice.
- Active strap resolution reads both sources, so exec, bootstrap, and destroy
  use runtime entries without another command-line option.
- Adding an already-active bare strap name is an idempotent no-op. The
  core-managed `env` strap cannot be added.
- Publishing, danger scanning, user settings, and dry-run behavior reuse the
  existing lifecycle machinery.

## Consequences

- Optional resources become opt-in per worktree without duplicating project
  config.
- Destroy uses the recorded activation and cleans up runtime resources.
- One-directional attachment survives: wtbs writes its own state and does not
  edit tracked project config.
- The lifecycle pipeline gains no new phase. Runtime add reuses the existing
  create and env-strap execution points.
- State is not a transaction across external services. A failed env strap can
  leave a successfully created resource active, but the persisted runtime entry
  makes later cleanup possible.
- There is no runtime remove verb. Destroy remains the resource cleanup point;
  a remove operation requires a separate resource-shape decision.
