#!/bin/sh
# os-widget-sonar for OPNsense: fetch the release package, check its checksum and signature, install it.
#   fetch -o - https://raw.githubusercontent.com/igortoledo007/opnsense-widget-sonar/main/install.sh | sh
# Remove:
#   fetch -o - https://raw.githubusercontent.com/igortoledo007/opnsense-widget-sonar/main/install.sh | sh -s -- --remove

main() {
	NAME=os-widget-sonar
	V=1.0
	SUM=130660eea91b8e1923f7367b8fb295490dd5b4d5927fb61f9851dd4eefcd54b8
	BASE=${PKG_BASE:-https://github.com/igortoledo007/opnsense-widget-sonar/releases/download/v$V}
	P=$NAME-$V.pkg

	[ "$(id -u)" = 0 ] || { echo "run this as root" >&2; exit 1; }
	[ -x /usr/local/sbin/opnsense-version ] || { echo "this is not an OPNsense system" >&2; exit 1; }
	have=$(pkg query %v "$NAME" 2>/dev/null)

	if [ "${1:-}" = "--remove" ]; then
		[ -n "$have" ] || { echo "$NAME is not installed"; exit 0; }
		pkg delete -y "$NAME" || exit 1
		if pkg info -e os-cache; then configctl webgui restart >/dev/null 2>&1; fi
		echo "removed: $NAME $have (a widget left on the dashboard can be removed there)"
		exit 0
	fi

	if [ "$have" = "$V" ]; then echo "$NAME $V is already installed"; exit 0; fi
	T=$(mktemp -d /tmp/$NAME.XXXXXX) || exit 1
	trap 'rm -rf "$T"' EXIT
	fetch -q -o "$T/$P" "$BASE/$P" || { echo "download failed, nothing installed" >&2; exit 1; }
	[ "$(sha256 -q "$T/$P")" = "$SUM" ] || { echo "checksum mismatch, nothing installed" >&2; exit 1; }
	cat > "$T/key.pub" <<'K'
-----BEGIN PUBLIC KEY-----
MCowBQYDK2VwAyEAREC5dtDOdk/MozojF0euFaIPoYYZGL3adwAAQ+egTV8=
-----END PUBLIC KEY-----
K
	fetch -q -o "$T/$P.sig" "$BASE/$P.sig" || { echo "signature download failed, nothing installed" >&2; exit 1; }
	openssl pkeyutl -verify -rawin -pubin -inkey "$T/key.pub" -in "$T/$P" -sigfile "$T/$P.sig" >/dev/null 2>&1 ||
		{ echo "signature check failed, nothing installed" >&2; exit 1; }
	echo "signature ok (Ed25519 key f4b8106502ac77152453e15664e876e3e3490d6225cbb8d5ab3df3dc4b52c521)"
	if [ -n "$have" ]; then
		echo "updating $NAME $have -> $V"
		pkg add -f "$T/$P" || exit 1
	else
		pkg add "$T/$P" || exit 1
	fi
	if pkg info -e os-cache; then configctl webgui restart >/dev/null 2>&1; fi
	echo "installed: add the Sonar widget on the dashboard (Lobby: Dashboard, edit, add widget)"
}

main "$@"
