#!/bin/zsh
set -euo pipefail

# Usage: ./scripts/bump_version.sh [patch|minor|major] "Short release summary"
BUMP_TYPE="${1:-patch}"
SUMMARY="${2:-Update WanderCraft}"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PBXPROJ="$REPO_ROOT/WanderCraft.xcodeproj/project.pbxproj"
CHANGELOG="$REPO_ROOT/CHANGELOG.md"

CURRENT_VER=$(grep -m1 "MARKETING_VERSION =" "$PBXPROJ" | sed -E 's/.*MARKETING_VERSION = ([0-9]+\.[0-9]+(\.[0-9]+)?);.*/\1/')
CURRENT_BUILD=$(grep -m1 "CURRENT_PROJECT_VERSION =" "$PBXPROJ" | sed -E 's/.*CURRENT_PROJECT_VERSION = ([0-9]+);.*/\1/')

IFS='.' read -r MAJOR MINOR PATCH _REST <<< "${CURRENT_VER}.0.0"

case "$BUMP_TYPE" in
  major)
    MAJOR=$((MAJOR + 1))
    MINOR=0
    PATCH=0
    ;;
  minor)
    MINOR=$((MINOR + 1))
    PATCH=0
    ;;
  patch)
    PATCH=$((PATCH + 1))
    ;;
  *)
    echo "Usage: $0 [patch|minor|major] \"Release summary\""
    exit 1
    ;;
esac

NEW_VER="${MAJOR}.${MINOR}.${PATCH}"
NEW_BUILD=$((CURRENT_BUILD + 1))
TODAY=$(date +%Y-%m-%d)

sed -i '' -E "s/MARKETING_VERSION = [0-9]+(\.[0-9]+)+;/MARKETING_VERSION = ${NEW_VER};/g" "$PBXPROJ"
sed -i '' -E "s/CURRENT_PROJECT_VERSION = [0-9]+;/CURRENT_PROJECT_VERSION = ${NEW_BUILD};/g" "$PBXPROJ"

if ! grep -q "## \[${NEW_VER}\]" "$CHANGELOG"; then
  TMP_FILE=$(mktemp)
  awk -v ver="$NEW_VER" -v dt="$TODAY" -v msg="$SUMMARY" '
    NR==1 { print; next }
    !inserted && /^## \[/ {
      printf "## [%s] - %s\n- %s\n\n", ver, dt, msg
      inserted=1
    }
    { print }
  ' "$CHANGELOG" > "$TMP_FILE"
  mv "$TMP_FILE" "$CHANGELOG"
fi

echo "Bumped version: v${CURRENT_VER} (#${CURRENT_BUILD}) -> v${NEW_VER} (#${NEW_BUILD})"
