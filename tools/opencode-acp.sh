#!/usr/bin/env bash
# ACP entrypoint: maps Cloud Agent / Console service-account secrets into
# OPENCODE_API_KEY, then starts `opencode acp`.
set -euo pipefail

export PATH="${HOME}/.opencode/bin:/usr/local/bin:${PATH:-/usr/bin:/bin}"
export OPENCODE_API_KEY="${OPENCODE_API_KEY:-${oc_service_account:-${oc_service_settings:-}}}"

if [[ -z "${OPENCODE_API_KEY}" ]]; then
  echo "opencode-acp: no OPENCODE_API_KEY / oc_service_account / oc_service_settings" >&2
fi

exec opencode acp "$@"
