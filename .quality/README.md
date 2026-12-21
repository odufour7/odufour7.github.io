# Website checks

Run the commands below from the repository root. The hooks run locally and the GitHub Actions workflow repeats them on pull requests and pushes to main.

## Setup on macOS

Use the Ruby installation that runs the site. Use a shell where both `node` and `bundle` are available.

```bash
brew install pre-commit node@24
export PATH="$(brew --prefix node@24)/bin:$PATH"
node --version
bundle install
npm ci --prefix .quality --ignore-scripts
pre-commit install --install-hooks
```

Repeat the install step for each clone.

## Routine use

- Before a commit: check the staged files, including merge markers, filename case, private keys, broken symlinks, file size (5 MiB), YAML and JSON; normalise source files and run Prettier, Stylelint, markdownlint and CSpell.
- Before a push: check bibliography data, build the working tree in a temporary directory, validate HTML, then check local links, anchors, images and assets. Commit the intended changes first: the local build reads the working tree.
- On GitHub: run both stages on the checked-out revision. External websites are not contacted to check links. A failed run is not a deployment gate by itself.

```bash
pre-commit run --all-files
git diff
pre-commit run --hook-stage pre-push --all-files
```
