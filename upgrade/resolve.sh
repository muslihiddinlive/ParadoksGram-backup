#!/usr/bin/env bash
# Resolves the known conflicts of merging an official tdesktop tag into ParadoksGram-Windows 'dev'.
# The upgrade workflow runs it inside the merge in progress (cwd = the Windows repo checkout), in
# a dry run as well. Anything it does not know about stays unresolved, and the workflow then
# refuses to push.
set -u

TAG="${1:-}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "resolve.sh for ${TAG:-?}"

is_unmerged() {
  git diff --name-only --diff-filter=U | grep -qx "$1"
}

# Keep only the fork's side (HEAD) of every conflict block in a file. Everything else in the
# file comes from upstream, as the merge already did.
keep_fork_side() {
  local f="$1"
  awk '
    /^<<<<<<< /            { inours = 1; next }
    /^=======\r?$/ && inours { inours = 0; skip = 1; next }
    /^>>>>>>> / && skip    { skip = 0; next }
    !skip                  { print }
  ' "$f" > "$f.resolved" && mv "$f.resolved" "$f" && git add -- "$f"
  echo "kept the fork side of the conflict block in $f"
}

# 1. Workflows. The fork keeps only its own (paradoks-*, mac-gate, win7-gate). When upstream
#    modified one the fork deleted, it stays deleted; when both added the same name, the fork's wins.
git diff --name-only --diff-filter=U | grep '^\.github/workflows/' | while read -r f; do
  if git cat-file -e "HEAD:$f" 2>/dev/null; then
    echo "workflow, keep the fork's version: $f"
    git checkout --ours -- "$f" && git add -- "$f"
  else
    echo "workflow, keep deleted: $f"
    git rm -q -f -- "$f"
  fi
done

# Upstream may also have ADDED workflows since: drop every workflow that dev did not have.
git ls-tree --name-only HEAD .github/workflows/ | LC_ALL=C sort > ../dev-workflows.txt
git ls-files .github/workflows | LC_ALL=C sort | LC_ALL=C comm -13 ../dev-workflows.txt - | while read -r f; do
  echo "drop new upstream workflow: $f"
  git rm -q -f -- "$f"
done

# 2. Files that BOTH sides added (the fork once copied new upstream files into dev): they are
#    upstream's own files, so upstream's final version wins.
git status --porcelain | awk '$1 == "AA" { print $2 }' | while read -r f; do
  echo "added by both, take upstream's version: $f"
  git checkout --theirs -- "$f" && git add -- "$f"
done

# 3. Telegram.rc: the fork's names (ParadoksGram), but the version numbers follow the tag.
rc=Telegram/Resources/winrc/Telegram.rc
if is_unmerged "$rc"; then
  keep_fork_side "$rc"
  if [[ "$TAG" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
    ver="${BASH_REMATCH[1]}.0"
    sed -i -E "s/(\"FileVersion\", \")[^\"]*(\")/\1${ver}\2/; s/(\"ProductVersion\", \")[^\"]*(\")/\1${ver}\2/" "$rc"
    git add -- "$rc"
    echo "set FileVersion and ProductVersion to $ver in $rc"
  fi
fi

# 4. Blocks that are only #include lines: keep both sides.
git diff --name-only --diff-filter=U | grep -v '^\.github/' | while read -r f; do
  [ -f "$f" ] || continue
  had=$(grep -c '^<<<<<<< ' "$f")
  [ "$had" -gt 0 ] || continue
  python3 "$HERE/resolve_includes.py" "$f"
  if ! grep -q '^<<<<<<< ' "$f"; then
    git add -- "$f"
    echo "fully resolved: $f"
  fi
done

echo "== still unmerged after resolve.sh: $(git diff --name-only --diff-filter=U | wc -l) =="
git status --porcelain | grep -E '^(DD|AU|UD|UA|DU|AA|UU) ' | awk '{print $1}' | sort | uniq -c
exit 0
