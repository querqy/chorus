#!/bin/bash

# This is because true is usually 1 in most programming contexts, however in linux and bash
# 0 usually means "success", so let's just be clear.
TRUE=1
FALSE=0

# Ansi color code variables
PROGRAM_NAME="QUICKSTART"
ERROR='\033[0;31m['$PROGRAM_NAME'] '
BLUE='\033[0;34m['$PROGRAM_NAME'] '
LIGHT_GRAY='\033[0;37m['$PROGRAM_NAME']    '
RESET='\033[0m' # No Color
BOLD_GREEN='\033[1;32m['$PROGRAM_NAME'] '
BOLD_RED='\033[1;31m['$PROGRAM_NAME'] '

# Each script owns its response files. Files also preserve results when exe
# runs in a pipeline subshell; child scripts get their own response directory.
CHORUS_RESPONSE_DIR=$(mktemp -d "${TMPDIR:-/tmp}/chorus-response.XXXXXX")
CHORUS_RESPONSE_OWNER_SUBSHELL=$BASH_SUBSHELL
RES="$CHORUS_RESPONSE_DIR/body"
trap '[ "$BASH_SUBSHELL" != "$CHORUS_RESPONSE_OWNER_SUBSHELL" ] || rm -rf "$CHORUS_RESPONSE_DIR"' EXIT

# Keep curl commands copyable at call sites. Transport options live here;
# verification stays explicit so callers can name failures or retry polls.
function exe() {
    [ "${1:-}" = curl ] || log_red "exe expects a curl command."
    shift
    local argument
    local output_args=(--output "$RES")
    for argument in "$@"; do
        case "$argument" in
            -o|--output|--output=*|-o?*) output_args=() ;;
        esac
    done
    : > "$RES"
    printf '1' > "$CHORUS_RESPONSE_DIR/exit"
    if command curl --silent --show-error --fail-with-body \
        --connect-timeout "${CURL_CONNECT_TIMEOUT:-5}" --max-time "${CURL_TIMEOUT:-600}" \
        "${output_args[@]}" --write-out '%{http_code}' "$@" > "$CHORUS_RESPONSE_DIR/http"; then
        printf '0' > "$CHORUS_RESPONSE_DIR/exit"
    else
        printf '%s' "$?" > "$CHORUS_RESPONSE_DIR/exit"
    fi
    if [ -s "$RES" ]; then
        jq . "$RES" 2>/dev/null || cat "$RES"
    fi
    # A failed request must reach its named verify call, even under set -e.
    return 0
}

function response_ok() {
    [ -f "$CHORUS_RESPONSE_DIR/exit" ] || return 1
    [ "$(cat "$CHORUS_RESPONSE_DIR/exit")" = 0 ] || return 1
    case "$(cat "$CHORUS_RESPONSE_DIR/http")" in
        2[0-9][0-9]) return 0 ;;
        *) return 1 ;;
    esac
}

function verify_response() {
    if ! response_ok; then
        [ ! -s "$RES" ] || cat "$RES" >&2
        log_red "$1 failed (curl exit $(cat "$CHORUS_RESPONSE_DIR/exit"), HTTP $(cat "$CHORUS_RESPONSE_DIR/http"))." >&2
    fi
}

function verify_solr_response() {
    verify_response "$1"
    check_solr_response "$(cat "$RES")" "$1"
}

function read_response() {
    response_ok && [ -s "$RES" ] || return 1
    jq -er "$1" "$RES"
}

# Poll a check command every 5 seconds until it succeeds, or stop after the timeout.
# The check runs quietly; its last error output is shown only if the wait times out.
# Usage: wait_until <timeout seconds> <timeout message> <command...>
function wait_until() {
    local deadline=$((SECONDS + $1)) message=$2
    shift 2
    until "$@" >/dev/null 2>"$CHORUS_RESPONSE_DIR/wait-error"; do
        if (( SECONDS >= deadline )); then
            cat "$CHORUS_RESPONSE_DIR/wait-error" >&2
            log_red "$message"
        fi
        printf '.'
        sleep 5
    done
    echo
}

function prerequisite_is_available() {
    COMMAND="command -v $1"
    if [ -x "$($COMMAND)" ]; then
        return $TRUE
    else
        return $FALSE
    fi
}

function log_major() {
    echo -e "${BLUE}$1${RESET}"
}

function log_minor() {
    echo -e "${LIGHT_GRAY}$1${RESET}"
}

function log_awesome() {
    echo
    echo -e "${RESET}${BOLD_GREEN}$1${RESET}"
    echo
}

function log_green() {
    echo -e "${BOLD_GREEN}$1${RESET}"
}

function log_red() {
    echo -e "${BOLD_RED}$1${RESET}"
    exit 1
}

# Solr reports a failed request in its JSON response, which curl doesn't treat as a failure,
# so check the response status and stop with Solr's error if it isn't 0.
function check_solr_response() {
    if [ "$(echo "$1" | jq -r '.responseHeader.status' 2>/dev/null)" != "0" ]; then
        echo "$1" | jq -r '.error.msg // .' 2>/dev/null || echo "$1"
        log_red "$2 failed, see Solr's error above."
    fi
}

function log_prerequisite_found() {
    #printf "${BOLD_GREEN}%23s %s ${RESET}\n" "$1 [FOUND]"
    echo -e "${BOLD_GREEN}Found prerequisite   : $1${RESET}"
}

function log_prerequisite_missing() {
    #printf "${BOLD_RED}%25s %s ${RESET}\n" "$1 [MISSING]"
    echo -e "${BOLD_RED}Missing prerequisite : $1${RESET}"
}

function check_prerequisites() {
    set +e
    PREREQUISITES=("curl" "jq" "docker" "zip")
    log_major "Checking availability of prerequisites..."
    COUNT_MISSING_PREQUISITES=0
    for PREREQUISITE in "${PREREQUISITES[@]}"
    do
        prerequisite_is_available "${PREREQUISITE}"
        PREREQ_AVAILABLE=$?
        if [ $PREREQ_AVAILABLE = $FALSE ]; then
            log_prerequisite_missing "${PREREQUISITE}"
            COUNT_MISSING_PREQUISITES=$((COUNT_MISSING_PREQUISITES+1))
        fi
    done

    if [[ $COUNT_MISSING_PREQUISITES = 0 ]]; then
        log_green "All prerequisites were found."
        set -e
    else
        log_red "Install missing prerequisites and try again."
        exit 1
    fi
}

function display_help_message() {
    echo -e "Use the option --with-offline-lab | -lab to include Quepid in Chorus."
    echo -e "Use the option --with-observability | -obs to include Grafana, Prometheus, and Solr Exporter services in Chorus."
    echo -e "Use the option --with-active-search-management | -active to include Active Search Management via SMUI in Chorus."    
    echo -e "Use the option --with-vector-search | -vector to include Vector Search services in Chorus."
    echo -e "Use the option --shutdown | -s to shutdown and remove the Docker containers and data."
    echo -e "Use the option --online-deployment | -online to update configuration to run on chorus.dev.o19s.com environment."
}
