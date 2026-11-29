#!/usr/bin/env bash
# upload site data to object storage: a snapshot of the day plus latest.json,
# which the site reads. Both are stored gzipped with Content-Encoding: gzip,
# so browsers unpack them on their own; by hand: curl --compressed, or gunzip
# after aws s3 cp
#
#   upload_data.sh <file.json>              upload, snapshot named by today (utc)
#   upload_data.sh --rollback yyyy_mm_dd    make that snapshot the latest again
#
# env, named as in .github/workflows/main.yaml (locally the makefile loads
# them from its env files):
#   AWS_ENDPOINT_URL AWS_DEFAULT_REGION AWS_S3_BUCKET
#   AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
#   PAGES_HOST         the site's host, for the final check of what it gets

set -euo pipefail

HEADERS=(--content-type application/json --content-encoding gzip)
LATEST_HEADERS=("${HEADERS[@]}" --cache-control "public, max-age=300")

usage() {
    cat >&2 <<EOF
usage: $0 <file.json>
       $0 --rollback yyyy_mm_dd
EOF
    exit 1
}

die() {
    echo "$*" >&2
    exit 1
}

require_env() {
    local var
    for var in "$@"; do
        [[ -n "${!var:-}" ]] || die "$var is not set"
    done
}

# an empty or broken file would blank the site
check_data() {
    local file="$1"
    jq -e 'length > 0' "$file" > /dev/null || die "$file: not json or empty"
}

publish() {
    local file="$1" gz
    check_data "$file"

    gz="$(mktemp)"
    trap "rm -f -- '$gz'" EXIT
    # -n: no name or time in the header, the same data gives the same bytes
    gzip -9 -n -c "$file" > "$gz"

    # snapshot first: if the second step fails, the site keeps the previous data
    aws s3 cp "$gz" "$PREFIX/$(date -u +%Y_%m_%d).json" "${HEADERS[@]}"
    aws s3 cp "$gz" "$PREFIX/latest.json" "${LATEST_HEADERS[@]}"
}

rollback() {
    local day="$1"
    [[ "$day" =~ ^[0-9]{4}_[0-9]{2}_[0-9]{2}$ ]] || die "$day: expected yyyy_mm_dd"
    # a server-side copy carries the source's metadata over unless told otherwise
    aws s3 cp "$PREFIX/$day.json" "$PREFIX/latest.json" \
        --metadata-directive REPLACE "${LATEST_HEADERS[@]}"
}

# what a browser on the site will get
show_latest() {
    curl -fsS -o /dev/null -D - -H "Origin: https://$PAGES_HOST" \
        "$AWS_ENDPOINT_URL/$AWS_S3_BUCKET/data/latest.json" \
        | grep -i -e '^content-type' -e '^content-encoding' -e '^cache-control' \
            -e '^access-control-allow-origin' -e '^vary'
}

main() {
    case "${1:-}" in
        --rollback) [[ $# -eq 2 ]] || usage ;;
        "" | -*) usage ;;
        *) [[ $# -eq 1 ]] || usage ;;
    esac

    require_env AWS_ENDPOINT_URL AWS_DEFAULT_REGION AWS_S3_BUCKET \
        AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY PAGES_HOST
    # newer aws cli sends checksums yandex rejects, https://github.com/aws/aws-cli/issues/9214
    export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
    export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required
    PREFIX="s3://$AWS_S3_BUCKET/data"

    if [[ "$1" == "--rollback" ]]; then
        rollback "$2"
    else
        publish "$1"
    fi
    show_latest
}

main "$@"
