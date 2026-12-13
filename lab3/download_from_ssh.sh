#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Использование: download_from_ssh.sh <пользователь@сервер> <путь-на-сервере> <локальная-папка>

Копирует содержимое удалённого каталога через rsync по SSH.
Вместо пользователь@сервер можно указать хост из ~/.ssh/config.
Относительный удалённый путь считается от домашнего каталога на сервере.

Пример:
  ./download_from_ssh.sh user@server '/work/lab4/run/innovus_impl' './results'
EOF
}

if [[ $# -eq 1 && ( $1 == -h || $1 == --help ) ]]; then
    usage
    exit 0
fi

if [[ $# -ne 3 || -z ${1:-} || ${1:-} == -* || -z ${2:-} || -z ${3:-} ]]; then
    usage >&2
    exit 2
fi

ssh_host=$1
remote_dir=$2
local_dir=$3

case "$remote_dir" in
    /*) ;;
    '~') remote_dir=. ;;
    '~/'*) remote_dir=./${remote_dir:2} ;;
    *) remote_dir=./$remote_dir ;;
esac

if [[ $local_dir != /* ]]; then
    local_dir=./$local_dir
fi

if ! command -v rsync >/dev/null; then
    printf 'Для запуска установите rsync.\n' >&2
    exit 1
fi

mkdir -p -- "$local_dir"
exec rsync -a --protect-args -e ssh -- "$ssh_host:${remote_dir%/}/" "$local_dir/"
