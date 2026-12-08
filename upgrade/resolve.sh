#!/usr/bin/env bash
# Resolves the known conflicts of merging an official tdesktop tag into ParadoksGram-Windows 'dev'.
# The upgrade workflow runs it inside the merge in progress (cwd = the Windows repo checkout).
# Anything it does not know about stays unresolved, and the workflow then refuses to push.
set -u

echo "resolve.sh for ${1:-?}"

# 1. The fork deleted the upstream workflows on purpose (only paradoks-win.yml is kept).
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

# 2. Two files have one conflict block each. Keep the fork's side of that block only (the
#    fork's /MAP linker flag, the ParadoksGram name in the exe properties). Everything else in
#    those files comes from upstream, as the merge already did.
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
for f in Telegram/CMakeLists.txt Telegram/Resources/winrc/Telegram.rc; do
  if git diff --name-only --diff-filter=U | grep -qx "$f"; then
    keep_fork_side "$f"
  fi
done

echo "== still unmerged after resolve.sh =="
git diff --name-only --diff-filter=U
exit 0
