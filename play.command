#!/bin/bash
# Village Mayors: get the newest version and start the game.
#
# Mac: double-click this file in Finder (or run ./play.command in Terminal).
# To try a branch that is still in review, run it in Terminal with the branch name:
#     ./play.command claude/project-thread-lgxaq6
# Anything after the branch name goes to the game, for example:
#     ./play.command "" --host --name=Jasper

cd "$(dirname "$0")" || exit 1
BRANCH="$1"
shift 2>/dev/null

if ! command -v git >/dev/null 2>&1; then
  echo "git is missing. On a Mac, run: xcode-select --install"
  read -r -p "Press Enter to close." _
  exit 1
fi

# Godot sometimes rewrites small files when it opens the project. Park them so the update can't fail.
if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "Parking local changes with 'git stash' (get them back with: git stash pop)"
  git stash push -m "play.command $(date '+%Y-%m-%d %H:%M')" >/dev/null
fi

echo "Fetching the newest version..."
git fetch --prune origin || echo "Could not reach GitHub, starting the version you already have."
if [ -n "$BRANCH" ]; then
  git checkout "$BRANCH" 2>/dev/null || git checkout -b "$BRANCH" "origin/$BRANCH" || exit 1
fi
git pull --ff-only || echo "Could not update this branch automatically; starting what you have."
echo "Now on: $(git rev-parse --abbrev-ref HEAD) ($(git log -1 --format='%h %s'))"

GODOT=""
for g in "/Applications/Godot.app/Contents/MacOS/Godot" "$HOME/Applications/Godot.app/Contents/MacOS/Godot"; do
  [ -x "$g" ] && GODOT="$g" && break
done
[ -z "$GODOT" ] && GODOT="$(command -v godot || command -v godot4)"
if [ -z "$GODOT" ]; then
  echo "Godot was not found. Put Godot.app in Applications (see README)."
  read -r -p "Press Enter to close." _
  exit 1
fi
"$GODOT" --path . -- "$@"
