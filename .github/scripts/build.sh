#!/usr/bin/env bash
# assemble a site into a directory from three sources: its sources in git,
# gridkit and ag-grid. The same script runs in ci and locally
#
#   build.sh <out_dir>
#
# env, named as in .github/workflows/main.yaml (locally the makefile loads
# them from its env files):
#   SITE_SRC GRIDKIT_REPO AG_GRID_URL AG_GRID_TARGET_PATH
#
# GRIDKIT_REPO and AG_GRID_URL may point to the network (ci) or to the local
# disk: a repo path, a file:// url
#
# a relative SITE_SRC is taken from the root of the git repo the script is
# run in, wherever in it that is

set -euo pipefail

usage() {
    echo "usage: $0 <out_dir>" >&2
    exit 1
}

die() {
    echo "$*" >&2
    exit 1
}

require_env() {
    local var
    for var in "$@"; do
        [[ -n "${!var:-}" ]] || die "$var is not set"
    done
}

# the directory is wiped before the build: only an empty one or a previous
# build (which has .nojekyll) may be
check_out_dir() {
    local dir="$1"
    if [[ -d "$dir" && -n "$(ls -A "$dir")" && ! -f "$dir/.nojekyll" ]]; then
        die "$dir is not empty and is not a previous build, refusing to wipe it"
    fi
}

# SITE_SRC as an absolute path
resolve_src() {
    local root
    if [[ "$SITE_SRC" == /* ]]; then
        echo "$SITE_SRC"
    else
        root="$(git rev-parse --show-toplevel)" || die "not inside a git repo"
        echo "$root/$SITE_SRC"
    fi
}

# only what git tracks, which is all ci sees: whatever is git-ignored locally,
# such as data, stays out
copy_sources() {
    local src="$1" dest="$2"
    git -C "$src" ls-files -z \
        | tar -C "$src" --null -T - -cf - \
        | tar -C "$dest" -xf -
}

add_gridkit() {
    local dest="$1" tmp
    tmp="$(mktemp -d)"
    # the trap covers a failure halfway, when the script exits before the rm
    trap "rm -rf -- '$tmp'" EXIT
    git clone --quiet --depth 1 "$GRIDKIT_REPO" "$tmp"
    cp -R "$tmp/src" "$dest/gridkit"
    rm -rf -- "$tmp"
    trap - EXIT
}

add_ag_grid() {
    local dest="$1"
    curl -fsSL "$AG_GRID_URL" -o "$dest/$AG_GRID_TARGET_PATH"
}

main() {
    [[ $# -eq 1 ]] || usage
    local site="$1" src

    require_env SITE_SRC GRIDKIT_REPO AG_GRID_URL AG_GRID_TARGET_PATH
    check_out_dir "$site"
    src="$(resolve_src)"

    rm -rf "$site"
    mkdir -p "$site"
    # marks the directory as a build for check_out_dir, even if this one fails
    # halfway. Also keeps jekyll off, though that matters only for pages
    # published from a branch: a deploy by actions skips jekyll anyway, and
    # upload-pages-artifact leaves dotfiles out
    touch "$site/.nojekyll"
    copy_sources "$src" "$site"
    add_gridkit "$site"
    add_ag_grid "$site"
}

main "$@"
