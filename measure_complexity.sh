#!/usr/bin/bash

measure_complexity() {
    local dir="${1-}"
    while [[ "$dir" != "/" && "$dir" == */ ]]; do
        dir="${dir%/}"
    done

    if [[ ! -d "$dir" ]]; then
        echo "Error: '$dir' is not a directory" >&2
        return 1
    fi

    local files=("${dir%/}"/*.lisp)
    if (( ${#files[@]} == 0 )) || [[ ! -e "${files[0]}" ]]; then
        echo "Error: no .lisp files found in '$dir'" >&2
        return 1
    fi

    echo "$dir"
    cccc "${files[@]}" | jq '.summary | {
        mean_sum: (((.cyclomatic.sum + .cognitive.sum) / 2) | round),
        max: ([.cyclomatic.max, .cognitive.max] | max)
    }'
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    set -euo pipefail
    if (( $# == 0 )); then
        set -- v1/ v2/
    fi
    for dir in "$@"; do
        measure_complexity "$dir"
    done
fi
