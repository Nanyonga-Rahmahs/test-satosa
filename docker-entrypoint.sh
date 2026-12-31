
#!/usr/bin/env bash
set -Eeuo pipefail

function file_env() {
    local var="$1"
    local fileVar="${var}_FILE"
    local def="${2:-}"

    if [ "${!var:-}" ] && [ "${!fileVar:-}" ]; then
        echo >&2 "ERROR: Both $var and $fileVar are set."
        exit 1
    fi

    local val="$def"

    if [ "${!var:-}" ]; then
        val="${!var}"
    elif [ "${!fileVar:-}" ]; then
        if [ ! -r "${!fileVar}" ]; then
            echo >&2 "ERROR: Cannot read ${!fileVar}"
            exit 1
        fi
        val="$(< "${!fileVar}")"
    fi

    export "$var"="$val"
    unset "$fileVar"
}

# Load SATOSA credentials.
function docker_setup_env() {
    file_env SAML2_BACKEND_KEY
    file_env SAML2_BACKEND_CERT
    file_env SAML2_FRONTEND_KEY
    file_env SAML2_FRONTEND_CERT
}

# Write credentials into the SATOSA configuration directory.
function docker_load_credentials() {

    local credentials=(
        SAML2_BACKEND_KEY
        SAML2_BACKEND_CERT
        SAML2_FRONTEND_KEY
        SAML2_FRONTEND_CERT
    )

    for var in "${credentials[@]}"; do
        local value="${!var:-}"

        if [ -n "$value" ]; then
            local filename

            case "$var" in
                SAML2_BACKEND_KEY)   filename="backend.key" ;;
                SAML2_BACKEND_CERT)  filename="backend.crt" ;;
                SAML2_FRONTEND_KEY)  filename="frontend.key" ;;
                SAML2_FRONTEND_CERT) filename="frontend.crt" ;;
            esac

            printf '%s\n' "$value" > "/etc/satosa/$filename"
            echo "Loaded $filename"
        fi
    done

    # Ensure credentials are supplied in pairs.
    if [ -n "${SAML2_BACKEND_KEY:-}" ] != [ -n "${SAML2_BACKEND_CERT:-}" ]; then
        echo >&2 "ERROR: Backend key and certificate must be supplied together."
        exit 1
    fi

    if [ -n "${SAML2_FRONTEND_KEY:-}" ] != [ -n "${SAML2_FRONTEND_CERT:-}" ]; then
        echo >&2 "ERROR: Frontend key and certificate must be supplied together."
        exit 1
    fi
}

function _main() {
    if [ "${1:0:1}" = '-' ]; then
        set -- gunicorn "$@"
    fi

    if [ "$1" = "gunicorn" ]; then
        docker_setup_env
        docker_load_credentials
        exec "$@"
    fi

    exec "$@"
}

_main "$@"
