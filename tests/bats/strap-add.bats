#!/usr/bin/env bats

setup() {
    export TMP_ORIGIN="$(mktemp -d)"
    export SCRIPT="$BATS_TEST_DIRNAME/../../wtbs.sh"
    export WTBS_SETTINGS_FILE="/nonexistent/wtbs-settings.yml"
    cd "$TMP_ORIGIN"
    git init -q
    git config user.email "test@example.com"
    git config user.name "Test User"
    git config core.autocrlf false

    mkdir -p .wtbs/straps/alpha .wtbs/straps/env
    cat > .wtbs/straps/alpha/create <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
source "${WTBS_LIB_DIR:?}/strap-lib.sh"
echo "$WTBS_BRANCH_SLUG:$WTBS_STRAP_ARGS_ALPHA" >> alpha-create.out
wtbs_state_set alpha.ready yes
EOF
    cat > .wtbs/straps/alpha/destroy <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "$WTBS_BRANCH_SLUG" > "$WTBS_MAIN_REPO/alpha-destroy.out"
EOF
    cat > .wtbs/straps/alpha/myverb <<'EOF'
#!/usr/bin/env bash
echo "alpha-verb:$WTBS_BRANCH_SLUG"
EOF
    cat > .wtbs/straps/env/create <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
source "${WTBS_LIB_DIR:?}/strap-lib.sh"
wtbs_env_set ALPHA_READY "$(wtbs_state_get alpha.ready)"
EOF
    chmod 755 .wtbs/straps/alpha/create .wtbs/straps/alpha/destroy .wtbs/straps/alpha/myverb .wtbs/straps/env/create
    printf 'straps: []\n' > .wtbs.yml
    git add .wtbs.yml .wtbs/straps
    git commit -q -m "fixture"
}

teardown() {
    if [[ -d "$TMP_ORIGIN" ]]; then
        git -C "$TMP_ORIGIN" worktree list --porcelain 2>/dev/null \
            | awk '/^worktree / {print $2}' \
            | while read -r wt; do
                [[ "$wt" == "$TMP_ORIGIN" ]] && continue
                git -C "$TMP_ORIGIN" worktree remove --force "$wt" 2>/dev/null || rm -rf "$wt"
            done
    fi
    rm -rf "$TMP_ORIGIN"
}

create_worktree() {
    local branch="$1"
    run "$SCRIPT" create "$branch"
    [ "$status" -eq 0 ]
    git worktree list --porcelain | awk '/^worktree /{print $2}' | grep -v "^$TMP_ORIGIN$"
}

@test "strap add runs create, consumes state, and activates verbs and destroy" {
    local wt
    wt="$(create_worktree feature/add)"
    cd "$wt"
    run "$SCRIPT" strap add "alpha(one;two)"
    [ "$status" -eq 0 ]
    grep -qx "feature_add:one;two" alpha-create.out
    grep -qx "ALPHA_READY=yes" .env
    grep -qx "wtbs.strap.0: alpha(one;two)" "$TMP_ORIGIN/.wtbs/worktrees/feature_add.yml"

    run "$SCRIPT" exec "$wt" myverb
    [ "$status" -eq 0 ]
    [[ "$output" == *"alpha-verb:feature_add"* ]]

    cd "$TMP_ORIGIN"
    run "$SCRIPT" destroy feature/add
    [ "$status" -eq 0 ]
    grep -qx "feature_add" alpha-destroy.out
}

@test "strap add is idempotent and bootstrap retains runtime activation" {
    local wt
    wt="$(create_worktree feature/rebootstrap)"
    cd "$wt"
    run "$SCRIPT" strap add alpha
    [ "$status" -eq 0 ]
    run "$SCRIPT" strap add alpha
    [ "$status" -eq 0 ]
    [[ "$output" == *"already active"* ]]
    [ "$(wc -l < alpha-create.out)" -eq 1 ]

    run "$SCRIPT" bootstrap
    [ "$status" -eq 0 ]
    [ "$(wc -l < alpha-create.out)" -eq 2 ]
}

@test "strap add dry-run has no side effects" {
    local wt
    wt="$(create_worktree feature/dry-add)"
    cd "$wt"
    run "$SCRIPT" strap add alpha --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"would run strap 'alpha' create"* ]]
    [[ "$output" == *"state: wtbs.strap.0: alpha"* ]]
    [[ "$output" == *"would activate strap 'alpha'"* ]]
    [ ! -f alpha-create.out ]
    [ ! -f "$TMP_ORIGIN/.wtbs/worktrees/feature_dry_add.yml" ]
    ! grep -q "^ALPHA_READY=yes$" .env
}

@test "strap add rejects unknown and core-managed straps without activation" {
    local wt
    wt="$(create_worktree feature/reject-add)"
    cd "$wt"
    run "$SCRIPT" strap add missing
    [ "$status" -eq 1 ]
    [[ "$output" == *"strap not found"* ]]
    run "$SCRIPT" strap add env
    [ "$status" -eq 1 ]
    [[ "$output" == *"core-managed"* ]]
    [ ! -f "$TMP_ORIGIN/.wtbs/worktrees/feature_reject_add.yml" ]
}

@test "failed strap create is not persisted" {
    mkdir -p .wtbs/straps/broken
    cat > .wtbs/straps/broken/create <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod 755 .wtbs/straps/broken/create
    git add .wtbs/straps/broken/create
    git commit -q -m "broken strap"

    local wt
    wt="$(create_worktree feature/failed-add)"
    cd "$wt"
    run "$SCRIPT" strap add broken
    [ "$status" -eq 1 ]
    [ ! -f "$TMP_ORIGIN/.wtbs/worktrees/feature_failed_add.yml" ]
}

@test "configured straps are already active" {
    printf 'straps: [alpha]\n' > .wtbs.yml
    git add .wtbs.yml
    git commit -q -m "activate alpha"
    local wt
    wt="$(create_worktree feature/configured-add)"
    cd "$wt"
    [ "$(wc -l < alpha-create.out)" -eq 1 ]
    run "$SCRIPT" strap add alpha
    [ "$status" -eq 0 ]
    [[ "$output" == *"already active"* ]]
    [ "$(wc -l < alpha-create.out)" -eq 1 ]
}

@test "strap add refuses the main repository" {
    run "$SCRIPT" strap add alpha
    [ "$status" -eq 1 ]
    [[ "$output" == *"main repo root"* ]]
}

@test "strap add from a worktree subdirectory uses the worktree root" {
    local wt
    wt="$(create_worktree feature/subdirectory)"
    mkdir -p "$wt/nested"
    cd "$wt/nested"
    run "$SCRIPT" strap add alpha
    [ "$status" -eq 0 ]
    grep -qx "feature_subdirectory:" "$wt/alpha-create.out"
    grep -qx "ALPHA_READY=yes" "$wt/.env"
    [ ! -e "$wt/nested/alpha-create.out" ]
    [ ! -e "$wt/nested/.env" ]
}

@test "strap add refuses a main repository subdirectory" {
    mkdir -p "$TMP_ORIGIN/nested"
    cd "$TMP_ORIGIN/nested"
    run "$SCRIPT" strap add alpha
    [ "$status" -eq 1 ]
    [[ "$output" == *"main repo root"* ]]
    [ ! -e "$TMP_ORIGIN/nested/alpha-create.out" ]
    [ ! -d "$TMP_ORIGIN/.wtbs/worktrees" ]
}

@test "configured straps shadow matching runtime activations" {
    local wt
    wt="$(create_worktree feature/shadow)"
    cd "$wt"
    run "$SCRIPT" strap add "alpha(runtime)"
    [ "$status" -eq 0 ]

    printf 'straps: ["alpha(configured)"]\n' > "$TMP_ORIGIN/.wtbs.yml"
    run "$SCRIPT" bootstrap
    [ "$status" -eq 0 ]
    [ "$(wc -l < alpha-create.out)" -eq 2 ]
    [[ "$(tail -n 1 alpha-create.out)" == "feature_shadow:configured" ]]
}
