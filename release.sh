#!/usr/bin/env bash
# Release any Turbo extension into this shared Blender extensions repository.
#
#   ./release.sh <extension source dir> <major.minor.patch> [--notes "text" | --notes-file file.md] [--dry-run] [--local]
#   ./release.sh --reindex      (only rebuild index.json / index.html, e.g. after editing template.html)
#
# 1. writes the version into the extension's blender_manifest.toml and builds the zip with Blender (`extension build`)
# 2. puts the zip here (older zips of the same extension are removed: the index only lists the newest one)
# 3. regenerates index.json + index.html with Blender (`extension server-generate --html`), so Blender can
#    - install / update from the repository URL  https://joseconseco.github.io/turbo_extensions/index.json
#    - install by drag and drop of a link from index.html (zip URL + ?repository=<index.json URL>)
# 4. in the extension repo: commits "Release <version>", tags it, pushes, makes a GitHub release with the zip
# 5. here: commits and pushes, GitHub Pages serves the new index
#
# --dry-run : build + index only, then put everything back (nothing committed or pushed)
# --local   : steps 1-3 and the commits / tag, but no push and no GitHub release (offline test)
# Needs: git, gh (logged in), Blender 4.2+ (`blender` on PATH, or BLENDER=/path/to/blender).
set -euo pipefail
die() { echo "release.sh: $*" >&2; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_URL="${REPO_URL:-https://joseconseco.github.io/turbo_extensions}"

if [ "${1:-}" = "--reindex" ]; then          # only regenerate index.json / index.html from the zips here (e.g. after a template change)
    BLENDER="${BLENDER:-blender}"
    "$BLENDER" --factory-startup --command extension server-generate --repo-dir "$HERE" --html \
        $( [ -f "$HERE/template.html" ] && echo --html-template "$HERE/template.html" ) >/dev/null 2>&1 || die "server-generate failed"
    enc=$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1] + "/index.json", safe=""))' "$REPO_URL")
    sed -i "s|repository=.%2Findex.json|repository=$enc|g" "$HERE/index.html"
    echo "reindexed: commit and push index.json / index.html"; exit 0
fi
src="${1:-}"; ver="${2:-}"; shift 2 || die "usage: ./release.sh <extension dir> <version> [--notes ..] [--dry-run] [--local]"
dry=0; local_only=0; notes=""; notes_file=""
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) dry=1 ;;
        --local) local_only=1 ;;
        --notes) notes="${2:?--notes needs a text}"; shift ;;
        --notes-file) notes_file="$(realpath "${2:?--notes-file needs a file}")"; shift ;;
        *) die "unknown option $1" ;;
    esac
    shift
done
[ -d "$src" ] && [ -f "$src/blender_manifest.toml" ] || die "no blender_manifest.toml in '$src'"
src="$(cd "$src" && pwd)"
[[ "$ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "version must be major.minor.patch, got '$ver'"
BLENDER="${BLENDER:-blender}"
command -v "$BLENDER" >/dev/null || die "Blender not found: set BLENDER=/path/to/blender"

id=$(sed -n 's/^id = "\(.*\)"/\1/p' "$src/blender_manifest.toml" | head -1)
cur=$(sed -n 's/^version = "\(.*\)"/\1/p' "$src/blender_manifest.toml" | head -1)
[ -n "$id" ] && [ -n "$cur" ] || die "no id / version in the manifest"
[ "$(printf '%s\n%s\n' "$cur" "$ver" | sort -V | tail -1)" = "$ver" ] || die "$ver is older than the current $cur"
git -C "$src" rev-parse -q --verify "refs/tags/$ver" >/dev/null && die "$id: tag $ver already exists"
[ -z "$(git -C "$src" status --porcelain)" ] || die "$id: uncommitted changes, commit them first"
[ -z "$(git -C "$HERE" status --porcelain -- '*.zip' index.json index.html)" ] || die "this repository has uncommitted index changes"
if [ "$dry" = 0 ] && [ "$local_only" = 0 ]; then
    gh auth status >/dev/null 2>&1 || die "gh is not logged in"
    git -C "$src" remote get-url origin >/dev/null 2>&1 || die "$id has no 'origin' remote"
    git -C "$HERE" remote get-url origin >/dev/null 2>&1 || die "turbo_extensions has no 'origin' remote"
fi

tmp=$(mktemp -d)
committed=0
restore() {
    git -C "$src" checkout -q -- blender_manifest.toml 2>/dev/null || true
    if [ "$committed" = 0 ]; then   # dry run or failure: only the generated files: index.json, index.html, zips
        git -C "$HERE" checkout -q -- index.json index.html 2>/dev/null || true
        git -C "$HERE" ls-files -z -- '*.zip' | xargs -0 -r git -C "$HERE" checkout -q -- 2>/dev/null || true
        git -C "$HERE" clean -qf -- '*.zip' index.json index.html 2>/dev/null || true
    fi
    rm -rf "$tmp"
}
trap restore EXIT

# 1. build
sed -i "s/^version = \".*\"/version = \"$ver\"/" "$src/blender_manifest.toml"
"$BLENDER" --factory-startup --command extension build --source-dir "$src" --output-dir "$tmp" >"$tmp/build.log" 2>&1 \
    || { tail -5 "$tmp/build.log" >&2; die "build failed"; }
zip="$tmp/${id}-${ver}.zip"
[ -f "$zip" ] || { tail -5 "$tmp/build.log" >&2; die "the build made no $zip"; }
echo "built $(basename "$zip") ($(du -h "$zip" | cut -f1))"

# 2. + 3. repository index
rm -f "$HERE/${id}"-[0-9]*.zip
cp "$zip" "$HERE/"
"$BLENDER" --factory-startup --command extension server-generate --repo-dir "$HERE" --html \
    $( [ -f "$HERE/template.html" ] && echo --html-template "$HERE/template.html" ) >"$tmp/gen.log" 2>&1 \
    || { tail -5 "$tmp/gen.log" >&2; die "server-generate failed"; }
# drag and drop links must name the repository with an absolute URL (Blender adds the repository from it)
enc=$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1] + "/index.json", safe=""))' "$REPO_URL")
sed -i "s|repository=.%2Findex.json|repository=$enc|g" "$HERE/index.html"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print("index:", ", ".join(p["id"]+" "+p["version"] for p in d["data"]))' "$HERE/index.json"

if [ "$dry" = 1 ]; then echo "dry run OK: nothing committed or pushed"; exit 0; fi

# 4. extension repo
msg="Release $ver"
[ -n "$notes" ] || [ -n "$notes_file" ] || {
    prev=$(git -C "$src" describe --tags --abbrev=0 2>/dev/null || true)
    notes=$(git -C "$src" log --format='- %s' ${prev:+$prev..}HEAD | grep -v -e '^- Release ' -e '^- Ignore ' || true)
    [ -n "$notes" ] || notes="Release $ver"
}
git -C "$src" diff --quiet || git -C "$src" commit -qam "$msg"     # no commit when the manifest already had this version
git -C "$src" tag -a "$ver" -m "$msg"
git -C "$HERE" add -A -- '*.zip' index.json index.html
git -C "$HERE" commit -qm "$id $ver"
committed=1
trap 'rm -rf "$tmp"' EXIT          # committed: the manifest keeps the new version from here on
if [ "$local_only" = 1 ]; then echo "local release done: $id $ver committed + tagged, nothing pushed"; exit 0; fi

git -C "$src" push -q origin HEAD "$ver"
if [ -n "$notes_file" ]; then
    gh release create "$ver" "$HERE/${id}-${ver}.zip" -R "$(git -C "$src" remote get-url origin)" --title "$ver" --notes-file "$notes_file"
else
    gh release create "$ver" "$HERE/${id}-${ver}.zip" -R "$(git -C "$src" remote get-url origin)" --title "$ver" --notes "$notes"
fi
git -C "$HERE" push -q origin HEAD

echo "released $id $ver -> $REPO_URL/index.json"
