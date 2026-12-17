#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
die() { echo "ERROR: $*" >&2; exit 1; }
[[ $(git branch --show-current) == master ]] || die "Release from master only"
[[ -z $(git status --porcelain) ]] || die "Commit or stash local changes first"
git fetch origin master --tags
[[ $(git rev-parse HEAD) == $(git rev-parse origin/master) ]] || die "Sync master with origin/master first"
current=$(tr -d '[:space:]' < VERSION)
[[ $current =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || die "Invalid current VERSION"
suggested="${current%.*}.$((10#${current##*.}+1))"
version="${1:-}"
if [[ -z $version ]]; then
  read -r -p "Current: $current. New version [$suggested]: " version
  version="${version:-$suggested}"
fi
[[ $version =~ ^(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){1,2}$ ]] || die "Use numeric version, e.g. 8.22 or 9.0.0"
[[ $version != "$current" ]] || die "Version unchanged"
tag="v$version"
if git show-ref --verify --quiet "refs/tags/$tag"; then die "Tag already exists"; fi
read -r -p "Publish $tag to origin/master? [y/N] " answer
[[ $answer == y || $answer == Y ]] || exit 0
shopt -s nullglob
projects=( */*.Tests.csproj )
(( ${#projects[@]} > 0 )) || die "No test projects found"
for project in "${projects[@]}"; do
  dotnet test "$project" -c Release
done
[[ -z $(git status --porcelain) ]] || die "Tests changed working tree"
printf '%s\n' "$version" > VERSION
git add -- VERSION
git commit -m "release: $version"
git tag -a "$tag" -m "Release $version"
git push --atomic origin master "refs/tags/$tag"
echo "Release submitted: https://github.com/vanitoo/docxml-processor/actions"
echo "https://github.com/vanitoo/docxml-processor/releases/tag/$tag"
