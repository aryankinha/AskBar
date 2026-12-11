#!/bin/bash
# ONE-TIME setup: create a stable self-signed code-signing identity so macOS keeps
# Screen Recording / Microphone / Speech permissions across rebuilds. TCC ties a
# grant to the app's code signature; ad-hoc rebuilds get a new cdhash and orphan
# the grant. This creates a local identity that stays stable.
#
# Adapted from Stealth's setup-signing.sh (MIT):
# https://github.com/vortechron/stealth
#
# Run once from this directory:   sudo ./setup-signing.sh
set -euo pipefail
cd "$(dirname "$0")"

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo:  sudo ./setup-signing.sh"
  exit 1
fi

REAL_USER="${SUDO_USER:-$USER}"
USER_HOME=$(eval echo "~$REAL_USER")
LOGIN_KC="$USER_HOME/Library/Keychains/login.keychain-db"

DIR=".signing"
mkdir -p "$DIR"
cd "$DIR"

echo "==> Generating self-signed code-signing certificate…"
cat > cert.conf <<'EOF'
[ req ]
distinguished_name = dn
prompt = no
x509_extensions = v3_ext
[ dn ]
CN = AskBar Local Signing
[ v3_ext ]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

openssl req -x509 -newkey rsa:2048 -keyout key.pem -out cert.pem \
  -days 3650 -nodes -config cert.conf >/dev/null 2>&1

openssl pkcs12 -export -inkey key.pem -in cert.pem \
  -out signing.p12 -passout pass:askbar -name "AskBar Local Signing" \
  -legacy -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 >/dev/null 2>&1

echo "==> Importing into $REAL_USER login keychain…"
sudo -u "$REAL_USER" security import signing.p12 \
  -k "$LOGIN_KC" -P askbar \
  -T /usr/bin/codesign -T /usr/bin/security \
  -A >/dev/null

echo "==> Trusting the certificate for code signing…"
security add-trusted-cert -d -r trustRoot \
  -p codeSign -k /Library/Keychains/System.keychain cert.pem

echo "==> Verifying identity is available…"
if sudo -u "$REAL_USER" security find-identity -v -p codesigning | grep -q "AskBar Local Signing"; then
  echo "✅ Signing identity ready. Now run:  ./build_dmg.sh"
else
  echo "⚠️  Identity not found after import. Check Keychain Access for 'AskBar Local Signing'."
  exit 1
fi
