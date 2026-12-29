#!/bin/bash
# Runs the plugin in a real Buildkite agent, with real pictures and the real container.
set -euo pipefail

home="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
site="$work/checkout"
plugin="$work/photo-check-buildkite-plugin.git"
mkdir -p "$site/static/new photos" "$site/content" "$work/builds" "$work/hooks" "$work/plugins"
git clone -q --bare "$home" "$plugin"
commit="$(git -C "$home" rev-parse HEAD)"

# One pixel, with a place in Toronto and a camera's serial number.
base64 -d > "$site/content/plain.png" <<< iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==
exiftool -q -o "$site/static/new photos/boat.png" -GPSLatitude=43.6532 -GPSLatitudeRef=N -GPSLongitude=79.3832 \
  -GPSLongitudeRef=W -SerialNumber=C02XK1 "$site/content/plain.png"
cp -R "$site" "$work/fresh"

# job SETTINGS: runs a step whose own command prints "The website is built", prints its log, returns its exit code.
job() {
  rm -rf "$site" && cp -R "$work/fresh" "$site"
  local code=0
  env -u CI BUILDKITE_PLUGINS="[{\"file://$plugin#$commit\":$1}]" BUILDKITE_BUILD_CHECKOUT_PATH="$site" BUILDKITE_JOB_ID=test \
    buildkite-agent bootstrap --phases plugin,command --command 'echo "The website is built"' --no-job-api \
    --agent test --organization test --pipeline test --pipeline-provider git --repository "$plugin" --commit "$commit" \
    --branch main --build-path "$work/builds" --hooks-path "$work/hooks" --plugins-path "$work/plugins" --plugin-validation \
    > "$work/log" 2>&1 || code=$?
  sed 's/^/    /' "$work/log"
  return "$code"
}

says() { grep -qF -- "$1" "$work/log" || { echo "MISSING: $1"; exit 1; }; }
silent() { if grep -qF -- "$1" "$work/log"; then echo "MUST NOT STAND IN THE LOG: $1"; exit 1; fi; }
# ends CODE NAME SETTINGS
ends() {
  local code=0
  echo "--- $2"
  job "$3" || code=$?
  [[ "$code" == "$1" ]] || { echo "ended with $code, not with $1"; exit 1; }
}

ends 1 "a photo with a position stops the step" '{"paths":"static"}'
says "static/new photos/boat.png"
says "carries the place where it was taken"
silent "The website is built"
silent "43.65"

ends 1 "a list, and two things to look for" '{"paths":["content","static/new photos"],"look-for":["location","owner"]}'
says "1 of 2 files need a look."
silent "C02XK1"

ends 0 "a folder without such a photo" '{"paths":["content"]}'
says "All 1 files are fine."
says "The website is built"

ends 0 "clean, then build" '{"look-for":["location","owner"],"clean":true}'
says "Cleaned in this workspace: 1"
says "The website is built"
[[ -z "$(exiftool -q -GPSPosition -SerialNumber "$site/static/new photos/boat.png")" ]]
[[ "$(find "$site" ! -user "$(id -un)")" == "" ]]

ends 1 "a credit is missing" '{"skip":"static","need":"credit"}'
says "names nobody who made it"

echo "--- a setting that does not exist"
if job '{"look-for":"gps"}'; then echo "must fail"; exit 1; fi
silent "The website is built"

echo "--- Docker cannot see the checkout"
# As in an agent that runs in a container of its own: the folder is there for the hook, not for Docker.
code=0
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v "$home:/plugin:ro" --workdir /only-in-here docker:cli \
  sh -c 'apk add -q bash && bash /plugin/hooks/pre-command' > "$work/log" 2>&1 || code=$?
sed 's/^/    /' "$work/log"
[[ "$code" != 0 ]] || { echo "must fail"; exit 1; }

echo "+++ All is well"
