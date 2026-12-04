#!/bin/sh
# Check custom packages for newer upstream releases.
#
# Uses xbps-src update-check(1): scrapes each package's distfiles/homepage
# (or its `update` override file) for newer versions. Custom templates are
# overlaid into void-packages first (no pull), same as build.sh.
#
# Usage: scripts/update.sh [pkg...]     # omit pkgs to check all
set -eu

. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh" # shuck: ignore=C003, C024

require_void_packages
require_xbps_src

pkgs=${*:-$(list_custom_pkgs)}
[ -n "$pkgs" ] || {
	warn "no custom packages"
	exit 0
}

# overlay custom templates so update-check sees them
"$CUSTOM_ROOT/scripts/sync.sh" --no-pull >/dev/null

found=0
for pkg in $pkgs; do
	if [ ! -f "$PKGS_DIR/srcpkgs/$pkg/template" ]; then
		warn "$pkg: no template in $PKGS_DIR/srcpkgs (skipped by sync?)"
		continue
	fi
	out=$(cd "$PKGS_DIR" && ./xbps-src update-check "$pkg" 2>&1) || {
		warn "$pkg: update-check failed"
		printf '%s\n' "$out" | sed 's/^/  /' >&2
		continue
	}
	case "$out" in
	*"NO VERSION"*)
		printf '%s[no-version]%s %s\n' "$C_BLUE" "$C_RESET" "$pkg"
		printf '%s\n' "$out" | sed 's/^/  /' >&2
		;;
	"")
		printf '%s[current]%s %s\n' "$C_GREEN" "$C_RESET" "$pkg"
		;;
	*)
		found=1
		printf '%s%s%s\n' "$C_YELLOW" "$out" "$C_RESET"
		;;
	esac
done

[ "$found" -eq 1 ] && printf '\n%supdates available%s - bump version=/checksum= in srcpkgs/\n' \
	"$C_BOLD" "$C_RESET"
exit 0
