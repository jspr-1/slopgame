# Notes for Claude

## How Jasper tests a branch
Jasper does not use `play.command`. When you hand over a branch, give the plain git commands to run
in Terminal inside the project folder, then say to re-run the project in Godot:

```
git fetch origin
git checkout <branch>
git pull
```

Then in Godot: Project > Reload Current Project, and press Play (F5).
If git refuses because of local changes (Godot rewrites small files), run `git stash` first.
