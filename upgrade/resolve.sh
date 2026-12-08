#!/usr/bin/env bash
# Resolves the known conflicts of merging an official tdesktop tag into ParadoksGram-Windows 'dev'.
# The upgrade workflow runs it inside the merge in progress (cwd = the Windows repo checkout).
# Anything it does not know about stays unresolved, and the workflow then refuses to push.
set -u

TAG="${1:-}"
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

# Keep both sides of every conflict block (for blocks that are just two added lines).
keep_both() {
  local f="$1"
  awk '
    /^<<<<<<< /    { next }
    /^=======\r?$/ { next }
    /^>>>>>>> /    { next }
    { print }
  ' "$f" > "$f.resolved" && mv "$f.resolved" "$f" && git add -- "$f"
  echo "kept both sides of the conflict block in $f"
}

# 1. The fork deleted the upstream workflows on purpose (only the paradoks-* ones are kept).
#    When upstream modified one of them, keep it deleted.
git status --porcelain | awk '$1 == "DU" { print $2 }' | while read -r f; do
  echo "keep deleted: $f"
  git rm -q -f -- "$f"
done

# Upstream may also have ADDED workflows since: drop every workflow that dev did not have.
git ls-tree --name-only HEAD .github/workflows/ | LC_ALL=C sort > ../dev-workflows.txt
git ls-files .github/workflows | LC_ALL=C sort | LC_ALL=C comm -13 ../dev-workflows.txt - | while read -r f; do
  echo "drop new upstream workflow: $f"
  git rm -q -f -- "$f"
done

# 2. Telegram/CMakeLists.txt: the fork's linker flag (/MAP) wins in its one block.
if is_unmerged Telegram/CMakeLists.txt; then
  keep_fork_side Telegram/CMakeLists.txt
fi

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

# 4. apiwrap.cpp: both sides are #include lines (the fork's paradoks_ghost.h and upstream's
#    new tgw_storage.h), both are needed.
if is_unmerged Telegram/SourceFiles/apiwrap.cpp; then
  keep_both Telegram/SourceFiles/apiwrap.cpp
fi

echo "== still unmerged after resolve.sh =="
git diff --name-only --diff-filter=U
exit 0
