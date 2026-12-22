# Handle args for subcmd: update
# shellcheck shell=bash
showhelp(){
printf "Syntax: %s update [OPTIONS]...

Fast-forward the checkout and re-deploy files. This can replace whole
directories including ~/.config/quickshell. Back up your files first.
Updates use conflict backups, separate from ./install.sh snapshots.
See docs/installation.md for coverage and rollback limits.

Options:
  -h, --help        Show this help message
  -p, --packages    Also (re)install/update dependencies (runs install step 1)
  -n, --dry-run     Preview the current checkout without pulling or deploying
  -f, --force       Non-interactive (don't confirm each command)
      --skip-pull   Don't 'git pull'; just re-deploy what's already checked out
      --skip-backup Don't back up clashing files before deploying
" "$0"
}

# `man getopt` to see more
para=$(getopt -o hpnf -l help,packages,dry-run,force,skip-pull,skip-backup -n "$0" -- "$@")
[ $? != 0 ] && echo "$0: Error when getopt, please recheck parameters." && exit 1

CHECK_PACKAGES=false
UPDATE_SKIP_PULL=false

eval set -- "$para"
while true ; do
  case "$1" in
    -h|--help) showhelp; exit ;;
    -p|--packages) CHECK_PACKAGES=true; shift ;;
    -n|--dry-run) DRY_RUN=true; ask=false; shift ;;
    -f|--force) ask=false; shift ;;
    --skip-pull) UPDATE_SKIP_PULL=true; shift ;;
    --skip-backup) SKIP_BACKUP=true; shift ;;
    --) shift; break ;;
    *) echo -e "$0: Wrong parameters."; exit 1 ;;
  esac
done
