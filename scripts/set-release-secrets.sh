#!/bin/bash
# Checks the Apple signing files, then stores the six release secrets on GitHub.
# Usage: scripts/set-release-secrets.sh [--repo-level] certificate.p12 AuthKey_XXXXXXXXXX.p8
#   --repo-level  Use repository secrets, for plans without environments on private repos.
set -euo pipefail

fail() { echo "error: $*" >&2; exit 1; }

scope=(--env release)
if [[ "${1:-}" == --repo-level ]]; then scope=(); shift; fi
[[ $# -eq 2 ]] || fail "usage: $0 [--repo-level] certificate.p12 AuthKey_XXXXXXXXXX.p8"
p12=$1 p8=$2
[[ -f "$p12" ]] || fail "no such file: $p12"
[[ -f "$p8" ]] || fail "no such file: $p8"
grep -q "BEGIN PRIVATE KEY" "$p8" || fail "$p8 is not an App Store Connect key"

command -v gh > /dev/null || fail "install the GitHub CLI first: brew install gh"
gh auth status > /dev/null 2>&1 || fail "sign in first: gh auth login"
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
if [[ ${#scope[@]} -gt 0 ]]; then
  gh api "repos/$repo/environments/release" > /dev/null || fail "$repo has no 'release' environment (or use --repo-level)"
fi

read -rsp "Password for $(basename "$p12"): " P12_PASSWORD; echo
export P12_PASSWORD
# Apple's openssl, because Homebrew's rejects the encryption Keychain Access uses.
subject=$(/usr/bin/openssl pkcs12 -in "$p12" -clcerts -nokeys -passin env:P12_PASSWORD 2> /dev/null \
  | /usr/bin/openssl x509 -noout -subject -nameopt multiline 2> /dev/null) || fail "wrong password, or not a .p12 with one certificate"
grep -q "commonName *= Developer ID Application:" <<< "$subject" || fail "this is not a Developer ID Application certificate"
/usr/bin/openssl pkcs12 -in "$p12" -nocerts -nodes -passin env:P12_PASSWORD 2> /dev/null | grep -q "PRIVATE KEY" \
  || fail "the .p12 has no private key; export it from My Certificates in Keychain Access"
team=$(sed -n 's/^ *organizationalUnitName *= *//p' <<< "$subject")
[[ "$team" =~ ^[A-Z0-9]{10}$ ]] || fail "could not read the team ID from the certificate"

guess=$(basename "$p8" .p8); guess=${guess#AuthKey_}
read -rp "Notarization key ID [$guess]: " key_id; key_id=${key_id:-$guess}
read -rp "Issuer ID (shown above the key list in App Store Connect): " issuer

echo "Checking the notarization key with Apple..."
xcrun notarytool history --key "$p8" --key-id "$key_id" --issuer "$issuer" > /dev/null || fail "Apple rejected the notarization key"

read -rp "Store the secrets for team $team in $repo (${scope[*]:-repository secrets})? [y/N] " answer
[[ "$answer" == [yY] ]] || fail "cancelled, nothing was stored"

# Values go through stdin, so they never show up in the process list.
store() { gh secret set "$1" --repo "$repo" ${scope[@]+"${scope[@]}"}; }
base64 -i "$p12" | tr -d '\n' | store DEVELOPER_ID_P12_BASE64
printf '%s' "$P12_PASSWORD" | store DEVELOPER_ID_P12_PASSWORD
printf '%s' "$team" | store APPLE_TEAM_ID
store NOTARY_KEY_P8 < "$p8"
printf '%s' "$key_id" | store NOTARY_KEY_ID
printf '%s' "$issuer" | store NOTARY_ISSUER_ID
echo "Done. Keep the .p12 and .p8 somewhere safe, such as a password manager, and delete the loose copies."
