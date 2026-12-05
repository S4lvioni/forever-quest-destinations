#!/usr/bin/env bash
set -euo pipefail

: "${CURSEFORGE_API_TOKEN:?Missing CURSEFORGE_API_TOKEN}"
: "${CURSEFORGE_PROJECT_ID:?Missing CURSEFORGE_PROJECT_ID}"
: "${ZIP_PATH:?Missing ZIP_PATH}"
: "${VERSION:?Missing VERSION}"
: "${GAME_VERSION:?Missing GAME_VERSION}"
: "${RELEASE_TYPE:?Missing RELEASE_TYPE}"
: "${CHANGELOG_PATH:?Missing CHANGELOG_PATH}"

case "$RELEASE_TYPE" in
  alpha|beta|release) ;;
  *) echo "Invalid CurseForge release type: $RELEASE_TYPE" >&2; exit 1 ;;
esac

[[ -f "$ZIP_PATH" ]] || { echo "ZIP not found: $ZIP_PATH" >&2; exit 1; }
[[ -f "$CHANGELOG_PATH" ]] || { echo "Changelog not found: $CHANGELOG_PATH" >&2; exit 1; }

versions_file="${RUNNER_TEMP:-/tmp}/curseforge-versions.json"
metadata_file="${RUNNER_TEMP:-/tmp}/curseforge-metadata.json"
response_file="${RUNNER_TEMP:-/tmp}/curseforge-response.json"

curl --fail --silent --show-error \
  -H "x-api-token: $CURSEFORGE_API_TOKEN" \
  "https://wow.curseforge.com/api/game/wow/versions" \
  -o "$versions_file"

game_version_id="$({
  jq --exit-status --raw-output \
    --arg version "$GAME_VERSION" \
    'map(select(.gameVersionTypeID == 88568 and .name == $version)) |
     if length == 1 then .[0].id else error("expected exactly one WoW Forever game version") end' \
    "$versions_file"
} 2>&1)" || {
  echo "CurseForge does not expose exactly one Forever version matching $GAME_VERSION." >&2
  echo "$game_version_id" >&2
  exit 1
}

jq --null-input \
  --arg display_name "Forever Quest Destinations $VERSION" \
  --argjson game_version_id "$game_version_id" \
  --arg release_type "$RELEASE_TYPE" \
  --rawfile changelog "$CHANGELOG_PATH" \
  '{
    displayName: $display_name,
    gameVersions: [$game_version_id],
    releaseType: $release_type,
    changelog: $changelog,
    changelogType: "markdown",
    relations: {
      projects: [
        { slug: "questie", type: "requiredDependency" }
      ]
    }
  }' > "$metadata_file"

http_code="$(curl --silent --show-error \
  --output "$response_file" \
  --write-out '%{http_code}' \
  -H "x-api-token: $CURSEFORGE_API_TOKEN" \
  -F "metadata=<$metadata_file;type=application/json" \
  -F "file=@$ZIP_PATH;type=application/zip" \
  "https://wow.curseforge.com/api/projects/$CURSEFORGE_PROJECT_ID/upload-file")"

if [[ "$http_code" != "200" ]]; then
  echo "CurseForge upload failed with HTTP $http_code." >&2
  if [[ -s "$response_file" ]]; then
    jq . "$response_file" 2>/dev/null || sed -n '1,80p' "$response_file"
  fi
  exit 1
fi

echo "CurseForge accepted Forever Quest Destinations $VERSION as $RELEASE_TYPE."

