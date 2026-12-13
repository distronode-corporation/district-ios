#!/usr/bin/env bash
#
# Harness for gsm-secret.sh, with a stub curl that records the URL it was asked for.
#
#   bash scripts/gsm-secret.test.sh
#
# Pins the project each release secret is read from: the owner-grade key in the
# restricted secrets project, everything else in distronode. A name read from the wrong
# project is a 403 at release time, which no other test would see.
#
# ⚠️ NO `set -e`: some of these cases assert a refusal.
set -uo pipefail

# ⛔ HERMETIC. An ambient GSM_PROJECT is one of the things under test.
for _leaked in $(env 2>/dev/null | sed -n 's/^\([A-Za-z_][A-Za-z0-9_]*\)=.*/\1/p' |
  grep -E '^(GITHUB_|GSM_|STUB_)'); do
  unset "$_leaked"
done

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PASS=0
FAIL=0
fail() {
  FAIL=$((FAIL + 1))
  echo "  x $1"
}
ok() {
  PASS=$((PASS + 1))
  echo "  . $1"
}
assert_eq() { if [ "$1" = "$2" ]; then ok "$3"; else fail "$3 - expected: $2 (got: $1)"; fi; }
assert_nonzero() { if [ "$1" != "0" ]; then ok "$2"; else fail "$2 - expected a non-zero exit, got 0"; fi; }

# ⛔ SETUP FAILURES ARE FATAL. Without the stub on PATH, gsm-secret.sh would reach the
# host's real curl and the network; only the cases below may fail without stopping.
setup_failed() {
  echo "  x setup: $1" >&2
  exit 1
}
TMPROOT="$(mktemp -d)" || setup_failed "mktemp"
trap 'rm -rf "$TMPROOT"' EXIT
mkdir -p "$TMPROOT/bin" || setup_failed "mkdir"
# The stub records its last argument (the URL) and its argv, and answers one payload.
cat >"$TMPROOT/bin/curl" <<'STUB' || setup_failed "writing the curl stub"
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB_LOG.argv"
printf '%s\n' "${!#}" >>"$STUB_LOG"
printf '{"payload":{"data":"%s"}}' "$(printf 'value' | base64)"
STUB
chmod +x "$TMPROOT/bin/curl" || setup_failed "chmod of the curl stub"
[ "$(PATH="$TMPROOT/bin:$PATH" command -v curl)" = "$TMPROOT/bin/curl" ] ||
  setup_failed "the curl stub is not the curl on PATH"

API=https://secretmanager.googleapis.com/v1/projects
read_one() { # name, then extra NAME=value pairs for env
  local name=$1
  shift
  : >"$TMPROOT/log"
  OUT="$(env PATH="$TMPROOT/bin:$PATH" STUB_LOG="$TMPROOT/log" GSM_ACCESS_TOKEN=token-XYZ "$@" \
    bash "$HERE/gsm-secret.sh" "$name" 2>&1)"
  RC=$?
  URL="$(cat "$TMPROOT/log")"
}

echo "gsm-secret.sh"
VAULT_NAMES="IOS_ASC_API_KEY_P8"
SHARED_NAMES="IOS_ASC_KEY_ID IOS_ASC_ISSUER_ID IOS_SENTRY_DSN SENTRY_EU_AUTH_TOKEN"
for n in $VAULT_NAMES; do
  read_one "$n"
  assert_eq "$URL" "$API/distronode-vault/secrets/$n/versions/latest:access" "$n is read from distronode-vault"
done
for n in $SHARED_NAMES; do
  read_one "$n"
  assert_eq "$URL" "$API/distronode/secrets/$n/versions/latest:access" "$n is read from distronode"
done
read_one IOS_ASC_API_KEY_P8
assert_eq "$OUT" "value" "the payload is decoded"
read_one IOS_ASC_KEY_ID GSM_PROJECT=elsewhere
assert_eq "$URL" "$API/distronode/secrets/IOS_ASC_KEY_ID/versions/latest:access" "an ambient GSM_PROJECT changes nothing"
read_one IOS_ASC_KEY_ID
if grep -q token-XYZ "$TMPROOT/log.argv"; then fail "the token reached curl's argv"; else ok "the token is never in curl's argv"; fi
read_one '../x'
assert_nonzero "$RC" "a name outside [A-Za-z0-9_-] is refused"
assert_eq "$URL" "" "  (and nothing is fetched)"

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
