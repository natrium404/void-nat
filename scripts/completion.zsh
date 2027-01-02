# Void-nat package name completion for the scripts/*.sh commands.
#
# Add to ~/.zshrc:
#   source ~/void-build/void-nat/scripts/completion.zsh

_void_nat_root=${${(%):-%x}:A:h:h} # scripts/ -> repo root

_void_nat_pkgs() {
	local -a dirs pkgs
	dirs=(
		"$_void_nat_root"/srcpkgs/*(N-/)
		"$_void_nat_root"/srcpkgs/*/*(N-/)
	)
	pkgs=()
	local d
	for d in "${dirs[@]}"; do
		[[ -f $d/template ]] && pkgs+=("${d:t}")
	done
	print -rl -- "${(@u)pkgs}"
}

_void_nat_add_pkgs() {
	local -a pkgs
	pkgs=( "${(@f)$(_void_nat_pkgs)}" )
	(( ${#pkgs} )) && compadd -- "${pkgs[@]}"
}

_void_nat() {
	local script=${${words[1]}##*/}
	local -a flags
	local takes_pkgs=1

	case $script in
	build.sh | bump.sh | check.sh | update.sh)
		flags=(-h --help)
		;;
	install.sh)
		flags=(--no-build -h --help)
		;;
	remove.sh)
		flags=(--yes -y -h --help)
		;;
	find.sh)
		flags=(-d --desc -h --help)
		;;
	sync.sh)
		flags=(--no-pull --dry-run -h --help)
		takes_pkgs=0
		;;
	clean.sh)
		flags=(--quiet -h --help)
		takes_pkgs=0
		;;
	purge.sh)
		# args: [--dry-run] {binpkgs|sources|masterdir|syscache|all} [pkg...]
		if (( CURRENT == 2 )); then
			compadd -- --dry-run binpkgs sources masterdir syscache all
			return
		fi
		local sub=${words[2]}
		if [[ $sub == --dry-run ]]; then
			if (( CURRENT == 3 )); then
				compadd -- binpkgs sources masterdir syscache all
			elif [[ ${words[3]} == binpkgs || ${words[3]} == sources ]]; then
				_void_nat_add_pkgs
			fi
		elif [[ $sub == binpkgs || $sub == sources ]]; then
			_void_nat_add_pkgs
		fi
		return
		;;
	bootstrap.sh)
		_path_files -/
		return
		;;
	*.sh)
		flags=(-h --help)
		;;
	esac

	if [[ $PREFIX == -* ]]; then
		(( ${#flags} )) && compadd -- "${flags[@]}"
	elif (( takes_pkgs )); then
		_void_nat_add_pkgs
	fi
}

compdef _void_nat \
	build.sh bump.sh check.sh clean.sh find.sh install.sh remove.sh \
	purge.sh sync.sh update.sh bootstrap.sh \
	scripts/build.sh scripts/bump.sh scripts/check.sh scripts/clean.sh \
	scripts/find.sh scripts/install.sh scripts/remove.sh scripts/purge.sh \
	scripts/sync.sh scripts/update.sh scripts/bootstrap.sh
