#!/usr/bin/env bash
set -euo pipefail
umask 077
work=$(mktemp -d "$RUNNER_TEMP/gram-listing.XXXXXXXX")
container=''
cleanup() {
  if [[ -n "$container" ]]; then docker rm "$container" >/dev/null; fi
  rm -rf "$work"
}
trap cleanup EXIT
[[ "$RELEASE_SOURCE_SHA" =~ ^[0-9a-f]{40}$ ]]
# Only the receiver-reviewed processor can edit the already validated ZIP.
curl --fail --silent --show-error --output "$work/chromiumListing.py" \
  "https://raw.githubusercontent.com/mytonwallet-org/mytonwallet/$RELEASE_SOURCE_SHA/deploy/chromiumListing.py"
(cd "$work" && sha256sum --check --status "$GITHUB_WORKSPACE/scripts/chromiumListing.sha256")
export DOCKER_CONFIG="$work/docker"
mkdir "$DOCKER_CONFIG" "$work/data"
image=ghcr.io/mytonwallet-org/gram-chrome-listing:main
printf '%s' "${GRAM_LISTING_TOKEN:?Missing Gram package reader}" | docker login ghcr.io -u "${GRAM_LISTING_USER:?Missing Gram package user}" --password-stdin
unset GRAM_LISTING_TOKEN
docker pull --quiet "$image"
digest=$(docker image inspect --format '{{index .RepoDigests 0}}' "$image")
container=$(docker create "$digest" /unused)
docker cp "$container:/listing/." "$work/data"
test -z "$(find "$work/data" ! -type d ! -type f -print -quit)"
python3 -I "$work/chromiumListing.py" "$work/data" "$1" "$RUNNER_TEMP/gram-presentation.json"
echo "Applied the Gram Chrome listing from $digest"
