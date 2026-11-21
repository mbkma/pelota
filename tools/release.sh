#!/usr/bin/env bash
# Builds a release of Pelota for Linux and Windows: exports both with Godot (the "Linux" and
# "Windows Desktop" presets of export_presets.cfg), packs each with the README and the license
# into an archive (Pelota-<version>-linux-x86_64.tar.gz, Pelota-<version>-windows-x86_64.zip)
# and writes their checksums (SHA256SUMS.txt), all into build/<version>/.
#
# Usage:
#   tools/release.sh [version] [--publish] [--force]
#
#   version    defaults to config/version of project.godot; another version is written there
#              first, so the game shows it
#   --publish  also tags the current commit v<version> (an existing tag is kept as it is; a
#              new one first gets the version and the release notes committed: project.godot
#              and CHANGELOG.md, if they changed), pushes the tag and creates a draft GitHub
#              release with the archives and the version's section of CHANGELOG.md
#              ("## Pelota <version>") as its notes (needs the gh CLI, logged in); review and
#              publish the draft on GitHub. Do not mark it as a pre-release: releases/latest
#              only leads to full releases. An existing build of the version is published as
#              it is, without building again (unless the version was just written)
#   --force    with --publish: builds again even if the version is built already
#
# The Godot binary is taken from $GODOT, or `godot` on the PATH; its export templates must be
# installed (Editor > Manage Export Templates).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"

VERSION=""
PUBLISH=false
FORCE=false
for arg in "$@"; do
	case "$arg" in
		--publish) PUBLISH=true ;;
		--force) FORCE=true ;;
		-h|--help) sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		*) VERSION="$arg" ;;
	esac
done
PROJECT_VERSION="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$ROOT/project.godot")"
VERSION="${VERSION:-$PROJECT_VERSION}"
NAME="Pelota-$VERSION"
OUT="$ROOT/build/$VERSION"
LINUX_ARCHIVE="$NAME-linux-x86_64.tar.gz"
WINDOWS_ARCHIVE="$NAME-windows-x86_64.zip"
ARCHIVES=("$OUT/$LINUX_ARCHIVE" "$OUT/$WINDOWS_ARCHIVE" "$OUT/SHA256SUMS.txt")

built() {
	for file in "${ARCHIVES[@]}"; do
		[[ -f "$file" ]] || return 1
	done
}

build() {
	if ! command -v "$GODOT" >/dev/null; then
		echo "Godot not found: set GODOT to the Godot binary." >&2
		exit 1
	fi
	# Templates live in a folder named after the version, e.g. 4.8.dev7 for 4.8.dev7.official.xyz
	GODOT_VERSION="$("$GODOT" --version | cut -d. -f1-3)"
	TEMPLATES="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$GODOT_VERSION"
	if [[ ! -d "$TEMPLATES" ]]; then
		echo "No export templates for Godot $GODOT_VERSION in $TEMPLATES." >&2
		echo "Install them in the editor: Editor > Manage Export Templates." >&2
		exit 1
	fi

	echo "Building $NAME with Godot $GODOT_VERSION into $OUT"
	rm -rf "$OUT"
	mkdir -p "$OUT/linux/$NAME" "$OUT/windows/$NAME"

	"$GODOT" --headless --path "$ROOT" --import
	"$GODOT" --headless --path "$ROOT" --export-release "Linux" "$OUT/linux/$NAME/Pelota.x86_64"
	"$GODOT" --headless --path "$ROOT" --export-release "Windows Desktop" \
		"$OUT/windows/$NAME/Pelota.exe"

	for platform in linux windows; do
		cp "$ROOT/tools/release_readme.txt" "$OUT/$platform/$NAME/README.txt"
		cp "$ROOT/LICENSE" "$OUT/$platform/$NAME/LICENSE"
	done
	chmod +x "$OUT/linux/$NAME/Pelota.x86_64"

	tar -czf "$OUT/$LINUX_ARCHIVE" -C "$OUT/linux" "$NAME"
	(cd "$OUT/windows" && zip -qr "../$WINDOWS_ARCHIVE" "$NAME")
	(cd "$OUT" && sha256sum "$LINUX_ARCHIVE" "$WINDOWS_ARCHIVE" > SHA256SUMS.txt)

	echo "Done:"
	ls -lh "${ARCHIVES[@]}"
}

# The notes of the version: its section of CHANGELOG.md, without the heading
release_notes() {
	awk -v heading="## Pelota $VERSION" '
		$0 == heading { found = 1; next }
		found && /^## / { exit }
		found { print }
	' "$ROOT/CHANGELOG.md"
}

if $PUBLISH; then
	NOTES="$(release_notes)"
	if [[ -z "${NOTES//[[:space:]]/}" ]]; then
		echo "CHANGELOG.md has no section \"## Pelota $VERSION\": write the release notes first." >&2
		exit 1
	fi
fi

# A build made before the version was set shows the old one, so it is built again
if [[ "$VERSION" != "$PROJECT_VERSION" ]]; then
	echo "Setting config/version of project.godot to $VERSION (was $PROJECT_VERSION)"
	sed -i "s/^config\/version=\".*\"$/config\/version=\"$VERSION\"/" "$ROOT/project.godot"
	FORCE=true
fi

if $PUBLISH && ! $FORCE && built; then
	echo "$NAME is built already, publishing it as it is (--force builds again):"
	ls -lh "${ARCHIVES[@]}"
else
	build
fi

if $PUBLISH; then
	TAG="v$VERSION"
	if git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
		echo "Tag $TAG exists already (at $(git -C "$ROOT" rev-parse --short "$TAG^{commit}")," \
			"HEAD is at $(git -C "$ROOT" rev-parse --short HEAD)), using it"
	else
		if ! git -C "$ROOT" diff --quiet HEAD -- project.godot CHANGELOG.md; then
			echo "Committing the version and the release notes"
			git -C "$ROOT" commit -m "Pelota $VERSION" -- project.godot CHANGELOG.md
		fi
		echo "Tagging the current commit $TAG"
		git -C "$ROOT" tag -a "$TAG" -m "Pelota $VERSION"
	fi
	git -C "$ROOT" push origin "$TAG"
	echo "Creating a draft GitHub release"
	(cd "$ROOT" && gh release create "$TAG" --draft --title "Pelota $VERSION" \
		--notes "$NOTES" \
		"${ARCHIVES[@]}")
fi
