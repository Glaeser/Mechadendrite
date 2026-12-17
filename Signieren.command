#!/bin/zsh -f
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 077
cd "${0:A:h}"
name="Mechadendrite Local Signing"
kc="$HOME/Library/Keychains/login.keychain-db"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { print -u2 -- "$1"; exit 1; }
generate() {
cat > "$tmp/config" <<END
[req]
prompt = no
distinguished_name = dn
x509_extensions = ext
[dn]
CN = $name
[ext]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
END
openssl req -new -x509 -nodes -newkey rsa:3072 -days 1825 -config "$tmp/config" -keyout "$tmp/key.pem" -out "$tmp/cert.pem" 2>"$tmp/log" || { cat "$tmp/log"; exit 1; }
openssl x509 -in "$tmp/cert.pem" -noout -subject -dates
}
if [[ ${1:-} == --test-certificate ]]; then
    generate
    openssl x509 -in "$tmp/cert.pem" -noout -text | grep -E 'Code Signing|CA:FALSE'
    exit 0
fi
[[ -f build.sh && -d Sources && -f Info.plist ]] || fail "Bitte im Projektordner starten."
[[ -f "$kc" ]] || fail "Anmeldeschlüsselbund fehlt."
if ! security find-certificate -c "$name" -p "$kc" > "$tmp/cert.pem"; then
    print "Einmalige Einrichtung für Mechadendrite"
    print "Erstellt einen privaten, nach dem Import nicht exportierbaren Schlüssel und ein selbstsigniertes Zertifikat im Anmeldeschlüsselbund."
    print "Gültigkeit fünf Jahre. Keine Änderung der Vertrauenseinstellungen. Keine Übertragung."
    read -r "answer?Zum Erstellen JA eingeben, sonst Eingabetaste zum Abbrechen: "
    [[ "$answer" == JA ]] || fail "Abgebrochen."
    generate
    security import "$tmp/key.pem" -k "$kc" -t priv -x -T ""
    rm -f "$tmp/key.pem"
    security import "$tmp/cert.pem" -k "$kc" -t cert
fi
id=$(openssl x509 -in "$tmp/cert.pem" -noout -fingerprint -sha1 | cut -d= -f2 | tr -d :)
[[ ${#id} == 40 ]] || fail "Ungültiger Fingerabdruck."
print "Signaturidentität $id"
mkdir "$tmp/project"
cp -R Sources Info.plist AppIcon.icns build.sh "$tmp/project/"
SIGN_IDENTITY="$id" /bin/zsh "$tmp/project/build.sh" || fail "Signierter Build fehlgeschlagen. Die bisherige App bleibt erhalten. Bei Zertifikatsfehlern in der Schlüsselbundverwaltung nur die Richtlinie Code-Signatur für Mechadendrite Local Signing prüfen."
app="$tmp/project/Mechadendrite.app"
probe="$tmp/Probe.app"
ditto "$app" "$probe"
mkdir -p "$probe/Contents/Resources"
echo test > "$probe/Contents/Resources/signature-test"
codesign -fs "$id" "$probe"
requirement() { codesign -dr - "$1" 2>&1 | sed -n 's/^designated => //p'; }
req=$(requirement "$app")
[[ -n "$req" && "$req" == *certificate* && "$req" == *de.basti.mechadendrite* && "$req" == "$(requirement "$probe")" ]] || fail "Signaturanforderung nicht stabil. Keine Installation."
for item in "$app" "$probe"; do
    codesign --verify --strict -R="identifier \"de.basti.mechadendrite\" and certificate leaf = H\"$id\"" "$item"
done
print "Zwei unterschiedliche App-Pakete geprüft. Gemeinsame Identität: $req"
if pgrep -x Mechadendrite >/dev/null; then
    read -r "answer?Bitte Mechadendrite mit ⌘Q beenden, dann Eingabetaste drücken. "
    if pgrep -x Mechadendrite >/dev/null; then fail "App läuft noch. Bitte erneut starten."; fi
fi
if [[ -d Mechadendrite.app ]]; then
    backup="Backup-$(date +%Y%m%d-%H%M%S).app"
    mv Mechadendrite.app "$backup"
fi
if ! ditto --noextattr "$app" Mechadendrite.app || ! codesign --verify -R="$req" Mechadendrite.app; then
    if [[ -d Mechadendrite.app ]]; then mv Mechadendrite.app "$tmp/failed.app"; fi
    if [[ -n ${backup:-} ]]; then mv "$backup" Mechadendrite.app; fi
    fail "Installation fehlgeschlagen."
fi
if [[ -n ${backup:-} && -d "$backup" ]]; then mv "$backup" "$tmp/previous.app"; fi
print "Fertig. Bitte für künftige Builds wieder Signieren.command verwenden. Die erste Freigabe kann erneut nötig sein."
open "$PWD/Mechadendrite.app"
