roc_url := "https://github.com/cosmoroc/roc.git"
roc_branch := "add-rp-mcu-targets"
mise_cache := justfile_directory() / ".cache/mise"
this_machine := os() + "-" + if arch() == "x86_64" { "amd64" } else { "arm64" }

export MISE_DATA_DIR := mise_cache / "data"
export MISE_CACHE_DIR := mise_cache / "cache"
export MISE_STATE_DIR := mise_cache / "state"
export MISE_TMP_DIR := mise_cache / "tmp"
export ZIG_LOCAL_CACHE_DIR := justfile_directory() / ".cache/zig-cache"
export ZIG_GLOBAL_CACHE_DIR := justfile_directory() / ".cache/zig-global-cache"

# Build Roc for the given systems, and pack it into .cache/release/.
build *systems="linux-amd64 linux-arm64 macos-arm64": setup
    @mise exec -- just build-release {{systems}}

# Check that the build for this machine can compile for the microcontrollers.
check:
    #!/bin/sh
    set -eu
    roc="$PWD/.cache/out/{{this_machine}}/roc/roc"
    "$roc" version
    cd .cache/roc/test/archive/mcu
    for target in arm32cortexm0plus arm32cortexm33 riscv32hazard3; do
        "$roc" build --no-cache --target="$target" --output="{{justfile_directory()}}/.cache/out/$target.a" \
            --replace-dep ./platform/main.roc "$PWD/platform/archive_main.roc" app.roc
    done

# Have GitHub Actions build the newest commit of the branch, and release it.
release:
    #!/bin/sh
    set -eu
    commit=$(git ls-remote --exit-code "{{roc_url}}" "refs/heads/{{roc_branch}}")
    tag="roc-$(printf %.8s "$commit")"
    released=$(mise exec -- gh release list --limit 1000 --json tagName --jq ".[].tagName | select(. == \"$tag\")")
    if [ -n "$released" ]; then
        printf '%s is already released. Delete it and build it again? [y/N] ' "$tag"
        read -r answer
        case $answer in y | Y | yes) ;; *) echo "Nothing changed."; exit ;; esac
        mise exec -- gh release delete "$tag" --cleanup-tag --yes
    fi
    mise exec -- gh workflow run build.yml

# Fetch the newest commit of the branch.
setup:
    #!/bin/sh
    set -eu
    if [ ! -e .cache/roc ]; then
        git clone --quiet --depth 1 --branch "{{roc_branch}}" "{{roc_url}}" .cache/roc
    else
        # The branch gets rebased, so pulling does not always work.
        git -C .cache/roc fetch --quiet --depth 1 "{{roc_url}}" "{{roc_branch}}"
        git -C .cache/roc checkout --quiet --detach FETCH_HEAD
    fi
    git -C .cache/roc log -1 --format='Roc %h: %s'

[private]
build-release *systems:
    #!/bin/sh
    set -eu
    mkdir -p .cache/release
    for system in {{systems}}; do
        case $system in
            linux-amd64) target=x86_64-linux-musl ;;
            linux-arm64) target=aarch64-linux-musl ;;
            macos-arm64) target=aarch64-macos.15.0-none ;;
            *) echo "Unknown system: $system" >&2; exit 1 ;;
        esac
        out="$PWD/.cache/out/$system/roc"
        rm -rf "$out"
        mkdir -p "$out"
        # The baseline CPU, so that it also runs on older computers.
        (cd .cache/roc && zig build build-release -Dtarget="$target" -Dcpu=baseline --prefix "$out" --prefix-exe-dir .)
        cp .cache/roc/LICENSE .cache/roc/legal_details "$out/"
        git -C .cache/roc rev-parse HEAD > "$out/VERSION"
        tar -C ".cache/out/$system" -cf - roc | zstd --quiet --force -19 --long=26 -T0 -o ".cache/release/roc-$system.tar.zst"
    done
    ls -l .cache/release
