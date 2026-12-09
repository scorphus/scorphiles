#!/bin/bash
# setup.sh: turns a Mac with Homebrew and this repo into the working setup.
# Safe to re-run: each step only does what is missing.
#   --dry-run   print what would be done, change nothing
#   --check     report what is missing or broken, change nothing; exits 1 if anything is
set -uo pipefail
cd "$(dirname "$0")"

MODE=${1:-}
run() { echo "+ $*"; [ "$MODE" = --dry-run ] || "$@"; }
FAILED=0
check() { if [ -z "$2" ]; then echo $'\e[32m✓\e[0m' "$1"; else echo $'\e[31m✗\e[0m' "$1"; echo "$2"; FAILED=1; fi; }

# stow packages; each folder mirrors its files' place under ~
PACKAGES="bat bin claude editorconfig fish ghostty git hammerspoon htop omf peco psql ruff tmux top vim yazi zed"
# created as real folders first, so stow links what is inside them, never the folder itself
REAL_DIRS="$HOME/.config $HOME/.config/fish $HOME/.config/fish/conf.d $HOME/.config/zed $HOME/.claude"
STOW="stow --ignore=TODO\.md -t $HOME"

echo "== packages"
if [ "$MODE" = --check ]; then
    check Brewfile "$(out=$(brew bundle check --file=Brewfile --verbose --no-upgrade 2>&1) || echo "$out")"
else
    # newer brew refuses third-party taps until they are trusted
    for tap in $(sed -n 's/^tap "\(.*\)"/\1/p' Brewfile); do run brew trust "$tap" || exit 1; done
    # install what is missing only: no `brew update`, no upgrades
    export HOMEBREW_NO_AUTO_UPDATE=1
    brew bundle check --file=Brewfile --no-upgrade >/dev/null || run brew bundle --file=Brewfile --no-upgrade || exit 1
fi

echo "== links"
for d in $REAL_DIRS; do
    if [ "$MODE" = --check ]; then
        check "$d is a real folder" "$([ -d "$d" ] && [ ! -L "$d" ] || echo "  missing or a link")"
    else
        [ -d "$d" ] || run mkdir -p "$d" || exit 1
    fi
done
for p in $PACKAGES; do
    if [ "$MODE" = --check ]; then
        check "$p" "$($STOW -n -v "$p" 2>&1 | grep -v '^WARNING: in simulation mode')"
    else
        run $STOW --restow "$p" || exit 1
    fi
done

echo "== bat"
# bat reads syntaxes from its cache only, so a new or changed syntax file needs a rebuild
stale_bat() { [ -z "$(find bat/.config/bat -type f -newer "$(bat --cache-dir)/syntaxes.bin" 2>&1)" ] || echo "  cache older than a syntax file"; }
if [ "$MODE" = --check ]; then
    check "bat cache" "$(stale_bat)"
else
    [ -z "$(stale_bat)" ] || run bat cache --build || exit 1
fi

echo "== omf"
OMF=$HOME/.local/share/omf
# the bundle's entries missing from omf's folders; omf names a repo without its plugin-/theme- prefix
missing_omf() {
    while read -r kind name; do
        name=${name##*/}; name=${name#plugin-}; name=${name#theme-}; name=${name%.git}
        dir=pkg; [ "$kind" = theme ] && dir=themes
        [ -d "$OMF/$dir/$name" ] || echo "  $kind $name"
    done < omf/.config/omf/bundle
}
if [ "$MODE" = --check ]; then
    check "omf installed" "$([ -d "$OMF" ] || echo "  $OMF missing")"
    check "omf bundle" "$(missing_omf)"
else
    if [ ! -d "$OMF" ]; then
        installer=$(mktemp)
        run curl -fsSL -o "$installer" https://raw.githubusercontent.com/oh-my-fish/oh-my-fish/master/bin/install || exit 1
        run fish "$installer" --noninteractive --yes || exit 1
    fi
    [ -z "$(missing_omf)" ] || run fish -c 'omf install' || exit 1
fi

echo "== tmux plugins"
THUMBS=$HOME/.tmux/plugins/tmux-thumbs
if [ "$MODE" = --check ]; then
    check "tmux-thumbs" "$([ -x "$THUMBS/target/release/tmux-thumbs" ] || echo "  $THUMBS/target/release/tmux-thumbs missing")"
else
    if [ ! -d "$THUMBS" ]; then
        run git clone -q https://github.com/fcsonline/tmux-thumbs "$THUMBS" || exit 1
        run git -C "$THUMBS" checkout -q ae91d5f || exit 1
    fi
    [ -x "$THUMBS/target/release/tmux-thumbs" ] || run cargo build -q --release --manifest-path "$THUMBS/Cargo.toml" || exit 1
fi

echo "== npm"
# what Homebrew does not have, installed with Homebrew's own npm so it lands in Homebrew's bin
NPM_PACKAGES="@moona3k/excalidraw-export"
NPM=$(brew --prefix)/bin/npm
missing_npm() { for p in $NPM_PACKAGES; do "$NPM" ls -g --depth=0 "$p" >/dev/null 2>&1 || echo "  $p"; done; }
if [ "$MODE" = --check ]; then
    check "npm packages" "$(missing_npm)"
else
    for p in $(missing_npm); do run "$NPM" install -g "$p" || exit 1; done
fi

if [ "$MODE" != --check ]; then
    echo "== macOS preferences"
    read -r -p "Apply macos.sh (asks for the sudo password)? [y/N] " answer
    if [ "${answer:-}" = y ]; then run ./macos.sh || exit 1; fi
fi

if [ "$MODE" = --check ]; then
    echo "== shells"
    check "fish starts clean" "$(fish -i -c exit 2>&1)"
    check "git config parses" "$(git config --list 2>&1 >/dev/null)"
fi

exit $FAILED
