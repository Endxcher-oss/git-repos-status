#!/usr/bin/env bash
# git-repos-status: summarizes branch, upstream divergence, pending changes and stashes of git repositories one level below the current directory.
set -u -o pipefail

use_color=0
auto_color=1

usage() {
  cat <<'EOF'
Usage: git-repos-status.sh [--no-color] [-h]

Print branch, upstream divergence, pending changes and stash counts for
git repositories in the current directory and its direct subdirectories.

Options:
  --no-color  Disable colored output.
  -h, --help  Show this help.
EOF
}

for arg in "$@"; do
  case $arg in
    --no-color) auto_color=0 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'git-repos-status: unknown option: %s\n\n' "$arg" >&2; usage >&2; exit 2 ;;
  esac
done

if ! command -v git >/dev/null 2>&1; then
  printf 'git-repos-status: git is not installed\n' >&2
  exit 1
fi

if [ "$auto_color" -eq 1 ] && [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != dumb ]; then
  use_color=1
fi

paint() {
  if [ "$use_color" -eq 1 ]; then
    printf '\033[%sm%s\033[0m' "$1" "$2"
  else
    printf '%s' "$2"
  fi
}

print_cell() {
  local plain=$1 colored=$2 width=$3 align=${4:-left}
  local pad=$((width - ${#plain}))
  [ "$pad" -lt 0 ] && pad=0
  if [ "$align" = right ]; then
    printf '%*s%s' "$pad" '' "$colored"
  else
    printf '%s%*s' "$colored" "$pad" ''
  fi
}

root=$(pwd -P)
repos=()

if [ -e "$root/.git" ]; then
  repos+=("$root")
fi

for candidate in "$root"/*/; do
  [ -d "$candidate" ] || continue
  candidate=${candidate%/}
  [ -e "$candidate/.git" ] || continue
  repos+=("$candidate")
done

names=()
branches=()
syncs=()
sync_codes=()
staged_counts=()
modified_counts=()
untracked_counts=()
stash_counts=()
states=()
state_codes=()

clean_repos=0
dirty_repos=0
conflict_repos=0
ahead_repos=0
behind_repos=0

for dir in "${repos[@]}"; do
  if ! git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
    continue
  fi

  name=${dir##*/}

  branch=$(git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null || true)
  if [ -n "$branch" ]; then
    if ! git -C "$dir" rev-parse --verify -q HEAD >/dev/null 2>&1; then
      branch="$branch (unborn)"
    fi
  else
    commit=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null || true)
    if [ -n "$commit" ]; then
      branch="(detached $commit)"
    else
      branch="(unborn)"
    fi
  fi

  upstream=$(git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)
  ahead=
  behind=
  if [ -n "$upstream" ]; then
    counts=$(git -C "$dir" rev-list --left-right --count 'HEAD...@{upstream}' 2>/dev/null || true)
    if [ -n "$counts" ]; then
      read -r ahead behind <<<"$counts"
    else
      ahead=-
      behind=-
    fi
  fi

  if [ -n "$upstream" ] && [ "$ahead" != - ]; then
    sync="↑$ahead ↓$behind"
    if [ "$ahead" -eq 0 ] && [ "$behind" -eq 0 ]; then
      sync_code=32
    else
      sync_code=33
    fi
  else
    sync=-
    sync_code=2
  fi

  staged=0
  modified=0
  untracked=0
  conflicts=0

  while IFS= read -r -d '' entry; do
    xy=${entry:0:2}
    x=${xy:0:1}
    y=${xy:1:1}
    case $xy in
      '??') untracked=$((untracked + 1)); continue ;;
      '!!') continue ;;
      DD|AU|UD|UA|DU|AA|UU)
        conflicts=$((conflicts + 1))
        modified=$((modified + 1))
        continue
        ;;
    esac
    if [ "$x" != ' ' ] && [ "$x" != '?' ]; then
      staged=$((staged + 1))
    fi
    if [ "$y" != ' ' ] && [ "$y" != '?' ]; then
      modified=$((modified + 1))
    fi
    if [ "$x" = R ] || [ "$x" = C ] || [ "$y" = R ] || [ "$y" = C ]; then
      read -r -d '' _renamed_from || true
    fi
  done < <(git -C "$dir" status --porcelain=v1 -z --untracked-files=normal 2>/dev/null)

  stash=$(git -C "$dir" stash list 2>/dev/null | wc -l)
  stash=${stash//[[:space:]]/}
  [ -n "$stash" ] || stash=0

  if [ "$conflicts" -gt 0 ]; then
    state=conflict
    state_code=31
    conflict_repos=$((conflict_repos + 1))
  elif [ "$staged" -gt 0 ] || [ "$modified" -gt 0 ] || [ "$untracked" -gt 0 ]; then
    state=dirty
    state_code=33
    dirty_repos=$((dirty_repos + 1))
  else
    state=clean
    state_code=32
    clean_repos=$((clean_repos + 1))
  fi

  if [ "$ahead" != - ] && [ -n "$ahead" ] && [ "$ahead" -gt 0 ]; then
    ahead_repos=$((ahead_repos + 1))
  fi
  if [ "$behind" != - ] && [ -n "$behind" ] && [ "$behind" -gt 0 ]; then
    behind_repos=$((behind_repos + 1))
  fi

  names+=("$name")
  branches+=("$branch")
  syncs+=("$sync")
  sync_codes+=("$sync_code")
  staged_counts+=("$staged")
  modified_counts+=("$modified")
  untracked_counts+=("$untracked")
  stash_counts+=("$stash")
  states+=("$state")
  state_codes+=("$state_code")
done

if [ "${#names[@]}" -eq 0 ]; then
  printf 'No git repositories found in %s\n' "$root"
  exit 0
fi

w_name=${#names[0]}
w_branch=${#branches[0]}
w_sync=${#syncs[0]}
w_staged=${#staged_counts[0]}
w_modified=${#modified_counts[0]}
w_untracked=${#untracked_counts[0]}
w_stash=${#stash_counts[0]}

for i in "${!names[@]}"; do
  [ "${#names[i]}" -gt "$w_name" ] && w_name=${#names[i]}
  [ "${#branches[i]}" -gt "$w_branch" ] && w_branch=${#branches[i]}
  [ "${#syncs[i]}" -gt "$w_sync" ] && w_sync=${#syncs[i]}
  [ "${#staged_counts[i]}" -gt "$w_staged" ] && w_staged=${#staged_counts[i]}
  [ "${#modified_counts[i]}" -gt "$w_modified" ] && w_modified=${#modified_counts[i]}
  [ "${#untracked_counts[i]}" -gt "$w_untracked" ] && w_untracked=${#untracked_counts[i]}
  [ "${#stash_counts[i]}" -gt "$w_stash" ] && w_stash=${#stash_counts[i]}
done

[ "$w_name" -lt 10 ] && w_name=10
[ "$w_branch" -lt 6 ] && w_branch=6
[ "$w_sync" -lt 4 ] && w_sync=4
[ "$w_staged" -lt 6 ] && w_staged=6
[ "$w_modified" -lt 8 ] && w_modified=8
[ "$w_untracked" -lt 9 ] && w_untracked=9
[ "$w_stash" -lt 5 ] && w_stash=5

printf '\n'
paint 1 "Repositories in $root"
printf '\n\n'

print_cell 'REPOSITORY' "$(paint 1 'REPOSITORY')" "$w_name"
printf '  '
print_cell 'BRANCH' "$(paint 1 'BRANCH')" "$w_branch"
printf '  '
print_cell 'SYNC' "$(paint 1 'SYNC')" "$w_sync"
printf '  '
print_cell 'STAGED' "$(paint 1 'STAGED')" "$w_staged" right
printf '  '
print_cell 'MODIFIED' "$(paint 1 'MODIFIED')" "$w_modified" right
printf '  '
print_cell 'UNTRACKED' "$(paint 1 'UNTRACKED')" "$w_untracked" right
printf '  '
print_cell 'STASH' "$(paint 1 'STASH')" "$w_stash" right
printf '  '
print_cell 'STATE' "$(paint 1 'STATE')" 5
printf '\n'

line_width=$((w_name + w_branch + w_sync + w_staged + w_modified + w_untracked + w_stash + 19))
printf '%*s\n' "$line_width" '' | tr ' ' '-'

for i in "${!names[@]}"; do
  print_cell "${names[i]}" "${names[i]}" "$w_name"
  printf '  '
  print_cell "${branches[i]}" "$(paint 36 "${branches[i]}")" "$w_branch"
  printf '  '
  print_cell "${syncs[i]}" "$(paint "${sync_codes[i]}" "${syncs[i]}")" "$w_sync"
  printf '  '
  print_cell "${staged_counts[i]}" "$(paint "$([ "${staged_counts[i]}" -eq 0 ] && echo 2 || echo 33)" "${staged_counts[i]}")" "$w_staged" right
  printf '  '
  print_cell "${modified_counts[i]}" "$(paint "$([ "${modified_counts[i]}" -eq 0 ] && echo 2 || echo 33)" "${modified_counts[i]}")" "$w_modified" right
  printf '  '
  print_cell "${untracked_counts[i]}" "$(paint "$([ "${untracked_counts[i]}" -eq 0 ] && echo 2 || echo 33)" "${untracked_counts[i]}")" "$w_untracked" right
  printf '  '
  print_cell "${stash_counts[i]}" "$(paint "$([ "${stash_counts[i]}" -eq 0 ] && echo 2 || echo 33)" "${stash_counts[i]}")" "$w_stash" right
  printf '  '
  print_cell "${states[i]}" "$(paint "${state_codes[i]}" "${states[i]}")" "${#states[i]}"
  printf '\n'
done

if [ "${#names[@]}" -eq 1 ]; then
  repository_word=repository
else
  repository_word=repositories
fi
parts=("${#names[@]} $repository_word" "$clean_repos clean")
[ "$dirty_repos" -gt 0 ] && parts+=("$dirty_repos dirty")
[ "$conflict_repos" -gt 0 ] && parts+=("$conflict_repos conflict")
[ "$ahead_repos" -gt 0 ] && parts+=("$ahead_repos ahead")
[ "$behind_repos" -gt 0 ] && parts+=("$behind_repos behind")

summary=
for part in "${parts[@]}"; do
  if [ -z "$summary" ]; then
    summary=$part
  else
    summary="$summary · $part"
  fi
done

printf '\n%s\n' "$summary"
