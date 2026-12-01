#!/usr/bin/env bash
# Creates a self-signed code-signing certificate ("AutoClick Local Signing") in the login keychain.
#
# Why: ad-hoc signatures change on every build, so macOS treats each rebuild as a new app and
# drops its Accessibility grant. Signing every build with the same certificate keeps the app's
# identity stable, so the grant survives rebuilds. The certificate is only for local development;
# it is not trusted by other Macs and can't be used for distribution.
#
# Safe to re-run: exits early if the identity already exists.
set -euo pipefail

NAME="${SIGN_NAME:-AutoClick Local Signing}"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
  echo "✓ '$NAME' already exists in the login keychain"
  exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PASS="$(openssl rand -hex 16)"

cat > "$WORK/cert.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
subjectKeyIdentifier = hash
EOF

echo "→ Generating certificate…"
openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
  -keyout "$WORK/key.pem" -out "$WORK/cert.pem" -config "$WORK/cert.cnf" 2>/dev/null

# 3DES/SHA1 PKCS#12 so macOS's `security import` can read it regardless of OpenSSL version.
openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" -name "$NAME" \
  -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 \
  -out "$WORK/cert.p12" -passout "pass:$PASS"

echo "→ Importing into login keychain (codesign is allowed to use the key)…"
security import "$WORK/cert.p12" -k "$KEYCHAIN" -P "$PASS" -T /usr/bin/codesign

echo "✓ Created '$NAME'. build-app.sh will now sign with it automatically."
echo "  If macOS asks whether codesign may use the key, choose 'Always Allow'."
