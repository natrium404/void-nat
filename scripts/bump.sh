#!/bin/sh
# Bump version= and checksum= for custom packages to the latest upstream
# release found by xbps-src update-check.
#
# Only handles simple templates: single distfile URL containing ${version},
# single checksum= line. Skips (with a warning) anything more complex -
# bump those by hand.
#
# Usage: scripts/bump.sh [pkg...]     # omit pkgs to bump all outdated
set -eu

. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh" # shuck: ignore=C003, C024

require_void_packages
require_xbps_src

pkgs=${*:-$(list_custom_pkgs)}
[ -n "$pkgs" ] || {
	warn "no custom packages"
	exit 0
}

command -v curl >/dev/null 2>&1 || die "curl not found"

# overlay so update-check sees current templates
"$CUSTOM_ROOT/scripts/sync.sh" --no-pull >/dev/null

bumped=0
skipped=0

bump_one() {
	pkg=$1
	mdir=$(custom_pkg_dir "$pkg") || {
		warn "$pkg: not found in $CUSTOM_SRC"
		return 1
	}
	tpl="$mdir/template"

	# newest candidate from update-check (output is version-sorted)
	out=$(cd "$PKGS_DIR" && ./xbps-src update-check "$pkg" 2>/dev/null) || {
		warn "$pkg: update-check failed"
		return 1
	}
	last=$(printf '%s\n' "$out" | grep -- '->' | tail -n1) || true
	[ -n "$last" ] || {
		printf '%s[current]%s %s\n' "$C_GREEN" "$C_RESET" "$pkg"
		return 0
	}
	new=${last##*-> }
	new=${new##*-}

	# template must be simple enough to auto-bump
	[ "$(grep -c '^checksum=' "$tpl")" -eq 1 ] || {
		warn "$pkg: multiple checksum= lines, bump manually"
		return 1
	}
	df=$(sed -n 's/^distfiles="\(.*\)"/\1/p' "$tpl" | head -n1)
	[ -n "$df" ] || {
		warn "$pkg: no distfiles=, bump manually"
		return 1
	}
	set -- $df
	[ "$#" -eq 1 ] || {
		warn "$pkg: multiple distfiles, bump manually"
		return 1
	}
	case "$df" in
	*'${version}'* | *'$version'*) ;;
	*)
		warn "$pkg: distfiles URL not version-templated, bump manually"
		return 1
		;;
	esac

	# render URL with the new version
	arch=$(uname -m)
	vmajor=${new%%.*}
	vminor=${new%.*}
	url=$(printf '%s' "$df" |
		sed -e "s/\\\${version%\\.\\*}/$vminor/g" \
			-e "s/\\\${version%%\\.\\*}/$vmajor/g" \
			-e "s/\\\${version}/$new/g" \
			-e "s/\\\$version/$new/g" \
			-e "s/\\\${archs}/$arch/g" \
			-e "s/\\\$archs/$arch/g")

	# download and hash before touching the template
	tmp=$(mktemp -d)
	trap 'rm -rf "$tmp"' EXIT INT TERM
	if ! curl -fsSL --max-time 300 -o "$tmp/distfile" "$url"; then
		warn "$pkg: failed to download $url"
		return 1
	fi
	sum=$(sha256sum "$tmp/distfile" | cut -d' ' -f1)
	rm -rf "$tmp"
	trap - EXIT INT TERM

	# all checks passed - edit template
	sed -i \
		-e "s/^version=.*/version=$new/" \
		-e "s/^revision=.*/revision=1/" \
		-e "s/^checksum=.*/checksum=$sum/" \
		"$tpl"

	printf '%s[bumped]%s   %s -> %s\n' "$C_GREEN" "$C_RESET" "$pkg" "$new"
	bumped=$((bumped + 1))
	return 0
}

for pkg in $pkgs; do
	bump_one "$pkg" || skipped=$((skipped + 1))
done

printf '\n%s%d bumped%s, %s%d skipped%s\n' \
	"$C_BOLD" "$bumped" "$C_RESET" "$C_YELLOW" "$skipped" "$C_RESET"
[ "$bumped" -gt 0 ] && printf 'next: scripts/build.sh <pkg>\n'
exit 0
