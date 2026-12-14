#!/usr/bin/env bash
# Runs store-notes.sh against a throwaway repository.
set -euo pipefail
export LC_ALL=C.UTF-8

script=$(realpath "$(dirname "$0")/store-notes.sh")
cd "$(mktemp -d)"
git init -q
git config user.email test@example.com
git config user.name test

fragment() {
  mkdir -p "store-notes/unreleased/$1"
  printf '%s\n' "$2" >"store-notes/unreleased/$1/de-DE.txt"
  printf '%s\n' "$3" >"store-notes/unreleased/$1/en-US.txt"
  git add store-notes
  git commit -qm "$1"
}
# release VERSION: archives the fragments like semantic-release does, then tags the release commit.
release() {
  "$script" archive "$1"
  git add -A store-notes
  git commit -q --allow-empty -m "chore(release): $1"
  git tag "$1"
}
expect() {
  [ "$1" = "$2" ] || {
    printf 'expected: %s\nactual: %s\n' "$2" "$1"
    exit 1
  }
}
fails() {
  if "$script" "$@" >/dev/null 2>&1; then
    echo "expected failure: $*"
    exit 1
  fi
}

fragment old 'Alt' 'Old'
release 1.0.0
fragment splash 'Der Startbildschirm ist jetzt hell.' 'The start screen is light now.'
fragment gone 'Weg' 'Gone'
git rm -rq store-notes/unreleased/gone
git commit -qm 'drop gone'
release 1.0.1
release 1.0.2
fragment umlaut "$(printf 'ä%.0s' {1..150})" 'Umlauts count as one character.'
git tag pr-umlaut
git mv store-notes/unreleased/umlaut store-notes/unreleased/umlauts
git commit -qm 'rename umlaut'
release 1.1.0-beta.1

# A prerelease leaves its fragments unarchived, and its notes include them.
expect "$("$script" notes 1.0.2 1.1.0-beta.1 en-US)" '• Umlauts count as one character.'
release 1.1.0

# Releases archive their fragments in the order they were added.
expect "$(<store-notes/1.0.1/en-US.txt)" '• The start screen is light now.'
[ ! -e store-notes/1.0.2 ] && [ ! -e store-notes/1.1.0-beta.1 ] && [ ! -e store-notes/unreleased ] || { echo 'unexpected archive'; exit 1; }
fails archive 1.1.0
expect "$("$script" versions 1.0.0 1.1.0 | tr '\n' ' ')" '1.0.1 1.1.0 '

# The previous release skips prereleases, and the first release has none.
expect "$("$script" previous 1.1.0)" 1.0.2
expect "$("$script" previous 1.0.0)" ''

# Notes of every release since the previous one, oldest first.
expect "$("$script" notes 1.0.0 1.1.0 de-DE)" "• Der Startbildschirm ist jetzt hell."$'\n'"• $(printf 'ä%.0s' {1..150})"
expect "$("$script" notes 1.0.0 1.1.0 en-US)" $'• The start screen is light now.\n• Umlauts count as one character.'
expect "$("$script" notes 1.0.1 1.0.2 en-US)" ''

# The App Store notes of every locale, which overrides replace, and which need both locales.
expect "$("$script" whatsnew 1.0.0 1.0.1)" '{"de-DE":"• Der Startbildschirm ist jetzt hell.","en-US":"• The start screen is light now."}'
expect "$("$script" whatsnew 1.0.1 1.0.2)" ''
expect "$(RELEASE_NOTES_DE='Neu' RELEASE_NOTES_EN='New' "$script" whatsnew 1.0.1 1.0.2)" '{"de-DE":"Neu","en-US":"New"}'
RELEASE_NOTES_DE='Neu' fails whatsnew 1.0.1 1.0.2
RELEASE_NOTES_DE=$(printf 'x%.0s' {1..4001}) RELEASE_NOTES_EN='New' fails whatsnew 1.0.1 1.0.2

# TestFlight shows the notes since the previous release, or a generic text without any.
generic='{"de-DE":"• Fehlerbehebungen und kleine Verbesserungen.","en-US":"• Bug fixes and minor improvements."}'
expect "$("$script" whattotest 1.0.1 2>/dev/null)" '{"de-DE":"• Der Startbildschirm ist jetzt hell.","en-US":"• The start screen is light now."}'
expect "$("$script" whattotest 1.0.0 2>/dev/null)" "$generic"
expect "$("$script" whattotest 1.0.2 2>/dev/null)" "$generic"

# Pull requests that release need a fragment, and every fragment needs both locales.
check_pr() { BASE=$1 HEAD=$2 TITLE=$3 AUTHOR=someone SKIP=${4:-false} "$script" pr; }
check_pr 1.0.1 1.0.2 'chore(ci): tidy up'
check_pr 1.0.1 1.0.2 'fix(deps): update' true
git checkout -q pr-umlaut
check_pr 1.0.2 pr-umlaut 'feat(ui): add umlauts'
git checkout -q -
# Archived versions hold several lines and are no fragments.
check_pr 1.1.0-beta.1 1.1.0 'docs(notes): reword'
BASE=1.0.1 HEAD=1.0.2 TITLE='fix(deps): update' AUTHOR='renovate[bot]' SKIP=false "$script" pr
BASE=1.0.1 HEAD=1.0.2 TITLE='fix(ui): change color' AUTHOR=someone SKIP=false fails pr
mkdir store-notes/broken
printf 'Kaputt\n' >store-notes/broken/de-DE.txt
fails check store-notes/broken
printf 'One\nTwo\n' >store-notes/broken/en-US.txt
fails check store-notes/broken
printf '%s\n' "$(printf 'x%.0s' {1..151})" >store-notes/broken/en-US.txt
fails check store-notes/broken

# The token verifies with the key's public half, however the private key was pasted.
node -e '
const crypto = require("crypto");
const { execFileSync } = require("child_process");
const { privateKey, publicKey } = crypto.generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const pem = privateKey.export({ format: "pem", type: "pkcs8" });
for (const key of [
  pem,
  pem.replace(/\n/g, "\r\n"),
  pem.replace(/\n/g, "\\n"),
  pem.replace(/\n/g, " "),
  pem.split("\n").filter((line) => !line.startsWith("-----")).join(""),
  Buffer.from(pem).toString("base64"),
]) {
  const env = { ...process.env, API_KEY_ID: "KEY", API_KEY_ISSUER_ID: "ISSUER", API_KEY_PRIVATE_KEY: key };
  const [header, payload, signature] = execFileSync(process.argv[1], ["token"], { env }).toString().trim().split(".");
  const valid = crypto.verify("sha256", Buffer.from(header + "." + payload),
    { dsaEncoding: "ieee-p1363", key: publicKey }, Buffer.from(signature, "base64url"));
  if (!valid) throw new Error("invalid token for the key " + JSON.stringify(key));
}
' "$script"

# A refused call logs the method, the path, and Apple's answer, which callers would discard.
mkdir bin
printf '#!/bin/sh\necho "{\\"errors\\": [\\"conflict\\"]}"\nexit 22\n' >bin/curl
chmod +x bin/curl
error=$(PATH="$PWD/bin:$PATH" BUNDLE_ID=app API_KEY_ID=KEY API_KEY_ISSUER_ID=ISSUER \
  API_KEY_PRIVATE_KEY=$(openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 2>/dev/null) \
  "$script" live 2>&1 >/dev/null || true)
[[ $error == *'::error::App Store Connect refused GET /v1/apps?filter[bundleId]=app: {"errors": ["conflict"]}'* ]] || {
  printf 'unexpected error output: %s\n' "$error"
  exit 1
}

echo ok
