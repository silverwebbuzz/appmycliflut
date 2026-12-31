#!/bin/bash
# Creates the Google Play upload key ONCE and connects it to the release build.
# Run from the project folder:  bash tool/create_upload_key.sh
# Never overwrites an existing key. Nothing it creates goes into Git.
set -euo pipefail
umask 077

PROPS="$(cd "$(dirname "$0")/.." && pwd)/android/key.properties"
KEY_DIR="${UPLOAD_KEY_DIR:-$HOME/eclinicpro-keys}"
KEY="$KEY_DIR/upload-keystore.jks"

for f in "$KEY" "$PROPS"; do
  if [ -e "$f" ]; then echo "Already exists, nothing changed: $f"; exit 1; fi
done

echo "Choose a password: 12 or more letters and numbers. It is not shown as you type."
read -rs -p "Password: " UPLOAD_PW; echo
read -rs -p "Again:    " AGAIN; echo
if [ "$UPLOAD_PW" != "$AGAIN" ]; then echo "The passwords are different."; exit 1; fi
if ! [[ "$UPLOAD_PW" =~ ^[A-Za-z0-9]{12,}$ ]]; then
  echo "Use at least 12 characters, letters and numbers only."; exit 1
fi
export UPLOAD_PW

mkdir -p "$KEY_DIR"
keytool -genkeypair -keystore "$KEY" -storetype PKCS12 -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass:env UPLOAD_PW -keypass:env UPLOAD_PW \
  -dname "CN=eClinicPro, O=Silver Webbuzz Pvt Ltd, L=Ahmedabad, ST=Gujarat, C=IN"

printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=upload\nkeyPassword=%s\n' \
  "$KEY" "$UPLOAD_PW" "$UPLOAD_PW" > "$PROPS"

echo
echo "Done. Key file: $KEY"
echo "Now back up that file AND the password somewhere safe, away from this Mac."
