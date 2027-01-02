#!/bin/sh
# Remove a custom package: uninstall from system, delete srcpkgs dir,
# and purge built binpkgs and downloaded sources.
#
# Usage: scripts/remove.sh [--yes] <pkg...>

set -eu

. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib.sh" # shuck: ignore=C003, C024

YES=0
while [ $# -gt 0 ]; do
	case "$1" in
	--yes | -y)
		YES=1
		shift
		;;
	-h | --help)
		sed -n '2,5p' "$0"
		exit 0
		;;
	*) break ;;
	esac
done

[ $# -gt 0 ] || die "usage: scripts/remove.sh [--yes] <pkg...>"

require_void_packages

# validate all pkgs before touching anything
for pkg in "$@"; do
	custom_pkg_dir "$pkg" >/dev/null || die "'$pkg' not found in $CUSTOM_SRC"
done

if [ "$YES" -eq 0 ]; then
	printf 'remove these packages? [y/N] '
	read -r ans || true
	case "$ans" in
	y | Y | yes | YES) ;;
	*) die "aborted" ;;
	esac
fi

for pkg in "$@"; do
	info "removing $pkg"
	mdir=$(custom_pkg_dir "$pkg")

	# uninstall from the live system, if installed
	if xbps-query -s "$pkg" >/dev/null 2>&1; then
		info "uninstalling $pkg from system"
		sudo xbps-remove -y "$pkg" || warn "xbps-remove failed for $pkg"
	else
		info "$pkg not installed on system, skipping uninstall"
	fi

	# purge built artifacts and sources (before removing the dir)
	"$CUSTOM_ROOT/scripts/purge.sh" binpkgs "$pkg"
	"$CUSTOM_ROOT/scripts/purge.sh" sources "$pkg"

	# delete the package source dir
	info "removing $mdir"
	rm -rf -- "$mdir"
	ok "$pkg removed"
done

ok "all done"
