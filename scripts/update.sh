#!/usr/bin/env bash
#
# update - one command for the whole maintenance run.
#
#     sudo update
#
#  1. git backup of whatever you changed    (also stages new files, otherwise nix cannot see them)
#  2. nix flake update                      (bump flake.lock)
#  3. build the new system (nix build, result not linked)
#  4. nixos-rebuild switch   --flake .#nixos  (reuses the build from 3)
#  5. flatpak update
#  6. nix-collect-garbage --delete-older-than 14d + nix-store --optimise
#  7. commit the lock bump, push
#
#     sudo update -m "why you changed it"
#
# Same, and the sentence becomes the title of the backup commit.
#
#     sudo update -slim
#
# Only rebuilds what is in /etc/nixos right now: stages new files (no commit,
# otherwise nix cannot see them), then steps 3 and 4. No backup commit, no
# flake update, no flatpaks, no garbage collection, no push.
#
# Commit messages are written for whoever reads the history later (you, or an
# AI handed the repo). If CHANGELOG.md got a new entry (AI assistants must add
# one, see CLAUDE.md), the entry's title becomes the commit title and its text
# goes into the body. -m wins over that. Without either, the title names the touched topics
# (module names like `roblox`, `hypr`, `flake`), its body lists every file as
# added/changed/removed. The lock-bump commit lists each flake input with old
# and new revision and date, plus the flatpaks that were updated and the
# generation switch. Read it with `git log` or `git log --stat` in /etc/nixos.
#
# Prints a summary at the end. Stops before step 4 if the build fails
# (flake.lock is restored if the bump was not committed yet).

set -euo pipefail

PATH="/run/current-system/sw/bin:/run/wrappers/bin:/usr/bin:/bin"
export PATH
export LC_ALL=C
# a maintenance script must never block on a password prompt. If the credential
# helper fails, the push fails and the summary reports it instead of hanging.
export GIT_TERMINAL_PROMPT=0

REPO=/etc/nixos
# how far back old generations are kept. Rebuilds are frequent enough here
# that a week of history is plenty, but two weeks leaves a real rollback window.
GC_OLDER_THAN="14d"

# every summary field is declared before the trap exists, so a failure on the
# very first line can still print a complete summary under `set -u`
S_BACKUP="-"; S_INPUTS="-"; S_BUILD="-"
S_FLATPAK="-"; S_GC="-"; S_OPT="-"
S_REMOTE="-"; S_REBOOT="-"; S_ERROR=""
KERNEL_BEFORE="unknown"; KERNEL_AFTER="unknown"
LOCK_BUMPED=0

usage() {
  printf '\nusage: sudo update [-m "why you changed it"]\n       sudo update -slim\n' >&2
}

SLIM=0
NOTE=""
while [ $# -gt 0 ]; do
  case "$1" in
    -slim|--slim) SLIM=1 ;;
    -m|--message)
      if [ $# -lt 2 ] || [ -z "$2" ]; then
        printf '%s needs a message\n' "$1" >&2; usage; exit 1
      fi
      NOTE="$2"; shift ;;
    *) printf 'unknown option: %s\n' "$1" >&2; usage; exit 1 ;;
  esac
  shift
done
if [ "$SLIM" = "1" ] && [ -n "$NOTE" ]; then
  # -slim never commits, so the message would silently vanish
  printf -- '-m does nothing with -slim (it commits nothing)\n' >&2; usage; exit 1
fi

if [ "$(id -u)" -ne 0 ]; then
  printf 'update needs root, run:\n\n    sudo update\n\n' >&2
  exit 1
fi

OWNER="${SUDO_USER:-$(stat -c %U "$REPO")}"
OWNER_HOME="$(getent passwd "$OWNER" | cut -d: -f6 || true)"
OWNER_HOME="${OWNER_HOME:-/root}"

# git and nix both have to write into $REPO as the repo's owner. Running them
# as root would leave root-owned files behind and git would start refusing the
# repo with "detected dubious ownership".
as_owner() {
  runuser -u "$OWNER" -- env HOME="$OWNER_HOME" PATH="$PATH" "$@"
}

if [ -t 1 ]; then
  B=$'\033[1m'; DIM=$'\033[2m'; OFF=$'\033[0m'
  RED=$'\033[31m'; GRN=$'\033[32m'; YLW=$'\033[33m'
else
  B=''; DIM=''; OFF=''; RED=''; GRN=''; YLW=''
fi

step() { printf '\n%s== %s%s\n' "$B" "$*" "$OFF"; }
ok()   { printf '   %s%s%s\n' "$GRN" "$*" "$OFF"; }
info() { printf '   %s%s%s\n' "$DIM" "$*" "$OFF"; }
bad()  { printf '   %s%s%s\n' "$RED" "$*" "$OFF"; }

human_kb() {
  awk -v k="${1:-0}" 'BEGIN {
    if (k < 0) k = -k
    split("KiB MiB GiB TiB PiB", u, " ")
    i = 1
    while (k >= 1024 && i < 5) { k /= 1024; i++ }
    printf "%.1f %s", k, u[i]
  }'
}

# join stdin lines with a separator. `paste -sd', '` cannot do this: paste
# cycles its delimiters one character at a time, so it yields "a,b c".
join_by() {
  awk -v s="$1" 'NR > 1 { printf "%s", s }
                 { printf "%s", $0 }
                 END { if (NR > 0) printf "\n" }'
}

# ---- commit message helpers ------------------------------------------------

# Staged paths -> short topic names, one per line:
#   modules/nixos/roblox.nix, modules/home/roblox.nix -> roblox
#   modules/home/dotfiles/hypr/...                     -> hypr
#   scripts/update.sh -> update, flake.nix/.lock -> flake, *.md -> docs
# default.nix only holds import lists, so it is left out (the module it imports
# shows up under its own name anyway).
staged_topics() {
  as_owner git -C "$REPO" diff --cached --name-only | awk -F/ '
    $1 == "modules" && $3 == "dotfiles" { print $4; next }
    $1 == "modules" && NF == 3 {
      t = $3; sub(/\.nix$/, "", t)
      if (t != "default") print t
      next
    }
    $1 == "scripts"            { t = $2; sub(/\.[^.]*$/, "", t); print t; next }
    $1 ~ /^flake\.(nix|lock)$/ { print "flake"; next }
    $1 ~ /\.md$/               { print "docs"; next }
    $1 == "hosts"              { print "host"; next }
                               { print $1 }' | sort -u
}

# At most 6 topics in a title, the rest as "+N more".
topics_title() {
  awk 'NR <= 6 { t = t (NR > 1 ? ", " : "") $0 }
       END { if (NR > 6) t = t " +" (NR - 6) " more"; print t }'
}

# One line per staged file: "added    path", capped so a 400-file commit
# doesn't turn into a 400-line message.
staged_file_list() {
  as_owner git -C "$REPO" diff --cached --name-status --find-renames | awk -F'\t' '
    { n++ }
    n > 40 { next }
    $1 ~ /^R/ { printf "renamed  %s -> %s\n", $2, $3; next }
    $1 == "A" { printf "added    %s\n", $2; next }
    $1 == "D" { printf "removed  %s\n", $2; next }
              { printf "changed  %s\n", $2 }
    END { if (n > 40) printf "... and %d more files\n", n - 40 }'
}

# The CHANGELOG.md entries added in this commit, without the diff's "+".
# A brand-new CHANGELOG.md is "added" as a whole, so only what comes after the
# `<!-- entries -->` marker counts. Leading blank lines are dropped.
staged_changelog() {
  as_owner git -C "$REPO" diff --cached -U0 -- CHANGELOG.md | awk '
    /^\+\+\+ / { next }
    /^\+/      { l[++n] = substr($0, 2); if (l[n] == "<!-- entries -->") start = n }
    END {
      for (i = start + 1; i <= n; i++) {
        if (!seen && l[i] ~ /^[[:space:]]*$/) continue
        seen = 1; print l[i]
      }
    }'
}

# Title of the first new entry: "## 2026-12-20 — Roblox via Sober" -> "Roblox via Sober",
# plus "(+N more)" when several entries were added at once.
changelog_title() {
  awk '/^## / {
         n++
         if (n == 1) { t = $0; sub(/^## +/, "", t); sub(/^[0-9]{4}-[0-9]{2}-[0-9]{2} *(—|-|·)? */, "", t) }
       }
       END { if (n > 1) t = t " (+" (n - 1) " more)"; if (n) print t }'
}

# `nix flake update` output ->"nixpkgs: a349d4b (2026-12-10) -> 6249d08 (2026-12-18)".
# Each input is printed as a name line followed by the old and the new URL.
flake_changes() {
  printf '%s\n' "$1" | awk '
    function rev(s, r) {
      if (match(s, /[?&]rev=[0-9a-f]+/)) { r = substr(s, RSTART, RLENGTH); sub(/.*rev=/, "", r); return substr(r, 1, 7) " " }
      if (match(s, /\/[0-9a-f]{40}[?\x27]/)) return substr(s, RSTART + 1, 7) " "
      return ""
    }
    function day(s) {
      if (match(s, /\([0-9]{4}-[0-9]{2}-[0-9]{2}\)/)) return substr(s, RSTART, RLENGTH)
      return ""
    }
    /(Updated|Added) input \x27/ {
      kind = ($0 ~ /Added/) ? "added" : "updated"
      name = $0; sub(/.*input \x27/, "", name); sub(/\x27.*/, "", name)
      k = 0; old = ""; next
    }
    name != "" && /\x27/ {
      k++; v = rev($0) day($0)
      if (kind == "added")  { printf "%s: added %s\n", name, v; name = ""; next }
      if (k == 1) old = v
      else        { printf "%s: %s -> %s\n", name, old, v; name = "" }
    }'
}

current_gen() {
  local link
  link="$(readlink /nix/var/nix/profiles/system 2>/dev/null || true)"
  link="${link##*/}"
  link="${link#system-}"
  printf '%s' "${link%-link}"
}

print_summary() {
  step "Summary"
  printf '   %-9s %s\n' "backup"   "$S_BACKUP"
  printf '   %-9s %s\n' "inputs"   "$S_INPUTS"
  printf '   %-9s %s\n' "system"   "$S_BUILD"
  printf '   %-9s %s\n' "flatpak"  "$S_FLATPAK"
  printf '   %-9s %s\n' "garbage"  "$S_GC"
  printf '   %-9s %s\n' "optimise" "$S_OPT"
  printf '   %-9s %s\n' "remote"   "$S_REMOTE"
  if [ -n "$S_ERROR" ]; then
    printf '   %-9s %s%s%s\n' "error" "$RED" "$S_ERROR" "$OFF"
  elif [ "$S_REBOOT" = "needed" ]; then
    printf '   %-9s %s%s%s\n' "reboot" "$YLW" \
      "$KERNEL_BEFORE -> $KERNEL_AFTER  (reboot required)" "$OFF"
  else
    printf '   %-9s %s\n' "reboot" "$KERNEL_AFTER (not required)"
  fi
}

on_error() {
  local line="${BASH_LINENO[0]:-?}"
  S_ERROR="failed near line $line - nothing after it ran"
  trap - ERR
  if [ "$LOCK_BUMPED" = "1" ]; then
    as_owner git -C "$REPO" checkout -- flake.lock || true
    S_ERROR="$S_ERROR (flake.lock restored)"
  fi
  printf '\n'
  print_summary
  printf '\n%supdate stopped%s\n' "$RED" "$OFF"
  exit 1
}
trap on_error ERR

GEN_BEFORE="$(current_gen)"
KERNEL_BEFORE="$(uname -r)"

if [ "$SLIM" = "1" ]; then
  # ---- slim: stage only -----------------------------------------------------
  step "Slim rebuild  (only steps 3 and 4)"
  as_owner git -C "$REPO" add -A
  S_BACKUP="skipped (-slim), new files staged, nothing committed"
  S_INPUTS="skipped (-slim)"
  ok "files staged"
else

# ---- 1. backup ------------------------------------------------------------
step "1/7  Backup"
as_owner git -C "$REPO" add -A
if as_owner git -C "$REPO" diff --cached --quiet; then
  S_BACKUP="working tree already clean"
  ok "$S_BACKUP"
else
  N="$(as_owner git -C "$REPO" diff --cached --numstat | wc -l | tr -d ' ')"
  TOPICS="$(staged_topics | topics_title)"
  FILES="$(staged_file_list)"
  CHANGES="$(staged_changelog)"
  CL_TITLE="$(printf '%s\n' "$CHANGES" | changelog_title)"
  # title: your -m sentence, else the new changelog entry, else the topics;
  # the date is in git anyway
  if [ -n "$NOTE" ]; then
    TITLE="$NOTE"
    BODY="${CHANGES:+$CHANGES$'\n\n'}topics: ${TOPICS:-none}"$'\n\n'"$FILES"
  elif [ -n "$CL_TITLE" ]; then
    TITLE="$CL_TITLE"
    BODY="$CHANGES"$'\n\n'"topics: ${TOPICS:-none}"$'\n\n'"$FILES"
  else
    TITLE="update: ${TOPICS:-config} ($N file$([ "$N" = "1" ] || echo s))"
    BODY="$FILES"
  fi
  as_owner git -C "$REPO" commit -q -m "$TITLE" -m "$BODY"
  SHORT="$(as_owner git -C "$REPO" rev-parse --short HEAD)"
  S_BACKUP="$N file(s) committed -> $SHORT"
  ok "$S_BACKUP"
fi

# ---- 2. flake inputs ------------------------------------------------------
step "2/7  Updating flake inputs"
# authenticated GitHub requests (via gh) - anonymous ones hit the API rate
# limit after a few runs and then silently keep the old inputs
GH_TOKEN_OPT=()
GH_TOKEN="$(as_owner gh auth token 2>/dev/null || true)"
if [ -n "$GH_TOKEN" ]; then
  GH_TOKEN_OPT=(--option access-tokens "github.com=$GH_TOKEN")
fi
if FLAKE_OUT="$(as_owner nix "${GH_TOKEN_OPT[@]}" flake update --flake "$REPO" 2>&1)"; then
  LOCK_BUMPED=1
  if [ -n "$FLAKE_OUT" ]; then
    printf '%s\n' "$FLAKE_OUT"
  fi
  S_INPUTS="$(printf '%s\n' "$FLAKE_OUT" \
    | sed -n "s/.*Updated input '\([^']*\)'.*/\1/p" | sort -u | join_by ', ' || true)"
  if [ -z "$S_INPUTS" ]; then
    S_INPUTS="none - already current"
  fi
  ok "$S_INPUTS"
else
  printf '%s\n' "$FLAKE_OUT"
  S_INPUTS="nix flake update failed"
  false
fi

fi # end of: not slim

# ---- 3. build -------------------------------------------------------------
step "3/7  Building"
# built as the repo owner; root never opens the git repo (libgit2 refuses
# repos owned by another user when run from the systemd service)
NEW_SYSTEM="$(as_owner nix build --no-link --print-out-paths "$REPO#nixosConfigurations.nixos.config.system.build.toplevel")"
ok "build passed"

# ---- 4. activate ----------------------------------------------------------
step "4/7  Activating"
# activate exactly what step 3 built (same as nixos-rebuild switch does)
nix-env -p /nix/var/nix/profiles/system --set "$NEW_SYSTEM"
"$NEW_SYSTEM/bin/switch-to-configuration" switch
GEN_AFTER="$(current_gen)"
if [ -n "$GEN_AFTER" ]; then
  S_BUILD="generation $GEN_BEFORE -> $GEN_AFTER"
else
  S_BUILD="rebuilt"
fi
ok "$S_BUILD"

if [ "$SLIM" = "1" ]; then
  S_FLATPAK="skipped (-slim)"; S_GC="skipped (-slim)"
  S_OPT="skipped (-slim)"; S_REMOTE="skipped (-slim), nothing committed or pushed"
else

# ---- 5. flatpaks ----------------------------------------------------------
step "5/7  Flatpaks"
FLATPAK_PENDING="$(flatpak remote-ls --updates --columns=name 2>/dev/null | join_by ', ' || true)"
if [ -n "$FLATPAK_PENDING" ]; then
  info "pending: $FLATPAK_PENDING"
  flatpak update --noninteractive
  S_FLATPAK="updated: $FLATPAK_PENDING"
else
  S_FLATPAK="already current"
fi
ok "$S_FLATPAK"

# ---- 6. garbage -----------------------------------------------------------
step "6/7  Garbage collection"
info "removing generations older than $GC_OLDER_THAN "
GC_OUT="$(nix-collect-garbage --delete-older-than "$GC_OLDER_THAN" 2>&1)"
GC_FREED="$(printf '%s\n' "$GC_OUT" | grep -oE '[0-9]+ store paths deleted, [0-9.]+ [KMGT]?i?B freed' | tail -1 || true)"
S_GC="${GC_FREED:-nothing to reclaim}"
ok "$S_GC"

info "hard-linking duplicate files"
OPT_OUT="$(nix-store --optimise 2>&1 || true)"
OPT_LINE="$(printf '%s\n' "$OPT_OUT" | grep -E 'bytes reclaimed' | tail -1 || true)"
if [ -n "$OPT_LINE" ]; then
  S_OPT="$OPT_LINE"
else
  S_OPT="done"
fi
ok "$S_OPT"

# ---- 7. record and push ---------------------------------------------------
step "7/7  Recording"
as_owner git -C "$REPO" add -A
if as_owner git -C "$REPO" diff --cached --quiet; then
  S_REMOTE="nothing new to commit"
else
  # what moved, so the history shows which nixpkgs/home-manager a generation ran on
  REC_BODY="$(flake_changes "${FLAKE_OUT:-}")"
  REC_BODY="${REC_BODY:-flake inputs: unchanged}"
  REC_BODY="$REC_BODY"$'\n\n'"flatpak: $S_FLATPAK"$'\n'"system: $S_BUILD"
  REC_TITLE="system update: $S_INPUTS"
  as_owner git -C "$REPO" commit -q -m "$REC_TITLE" -m "$REC_BODY"
  SHORT="$(as_owner git -C "$REPO" rev-parse --short HEAD)"
  S_REMOTE="committed $SHORT"
fi
LOCK_BUMPED=0
BRANCH="$(as_owner git -C "$REPO" rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')"
AHEAD="$(as_owner git -C "$REPO" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
if [ "$AHEAD" -gt 0 ]; then
  if PUSH_OUT="$(as_owner git -C "$REPO" push 2>&1)"; then
    S_REMOTE="pushed $AHEAD commit(s) to $BRANCH"
    ok "$S_REMOTE"
  else
    printf '%s\n' "$PUSH_OUT"
    S_REMOTE="$S_REMOTE, push FAILED (run: git push)"
    bad "$S_REMOTE"
  fi
fi

# remember when the last update went through (read by the bar's reminder)
mkdir -p /var/lib/nixos-update
date +%s > /var/lib/nixos-update/last-success
chmod 644 /var/lib/nixos-update/last-success

fi # end of: not slim

# ---- reboot check ---------------------------------------------------------
KPATH="$(readlink /run/current-system/kernel 2>/dev/null || true)"
KDIR="$(basename "$(dirname "$KPATH")")"
KDIR="${KDIR##*-linux-}"
if [ -n "$KDIR" ] && [ "$KDIR" != "." ]; then
  KERNEL_AFTER="$KDIR"
fi
S_REBOOT="not required"
for part in kernel kernel-modules; do
  if [ "$(readlink "/run/booted-system/$part" 2>/dev/null || true)" != \
       "$(readlink "/run/current-system/$part" 2>/dev/null || true)" ]; then
    S_REBOOT="needed"
  fi
done

trap - ERR
print_summary

printf '\n'
exit 0
