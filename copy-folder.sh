#!/usr/bin/env bash
set -euo pipefail

if (( $# != 2 )); then
    printf 'Использование: %s ЛОКАЛЬНАЯ_ПАПКА user@host:КАТАЛОГ_НАЗНАЧЕНИЯ\n' "$0" >&2
    exit 2
fi

if [[ ! -d "$1" ]]; then
    printf 'Локальная папка не найдена: %s\n' "$1" >&2
    exit 2
fi

destination=$2
if [[ ! "$destination" =~ ^[^/:]+:[^:].*$ ]]; then
    printf 'Укажите назначение в формате user@host:/путь\n' >&2
    exit 2
fi

source_dir=$(cd -- "$1" && pwd -P)
if [[ "$source_dir" == / ]]; then
    printf 'Укажите конкретную папку внутри корневого каталога.\n' >&2
    exit 2
fi

exec rsync --archive -s -e ssh -- "$source_dir" "${destination%/}/"
