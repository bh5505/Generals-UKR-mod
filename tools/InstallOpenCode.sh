#!/usr/bin/env bash
# Install OpenCode 2.x as the project harness (ACP agent: `opencode acp`).
# Idempotent. Safe for Cloud Agent environment `install` scripts.
set -euo pipefail

INSTALL_URL="${OPENCODE_INSTALL_URL:-https://opencode.ai/v2/install}"
BIN_DIR="${HOME}/.opencode/bin"
LINK_DIR="${OPENCODE_LINK_DIR:-/usr/local/bin}"

curl -fsSL "$INSTALL_URL" | bash -s -- --no-modify-path

if [[ ! -x "$BIN_DIR/opencode" ]]; then
  echo "InstallOpenCode: missing executable at $BIN_DIR/opencode" >&2
  exit 1
fi

# Login shells often skip ~/.bashrc; put the binary on the default PATH.
if [[ -w "$LINK_DIR" ]] || command -v sudo >/dev/null 2>&1; then
  if [[ -w "$LINK_DIR" ]]; then
    ln -sfn "$BIN_DIR/opencode" "$LINK_DIR/opencode"
  else
    sudo ln -sfn "$BIN_DIR/opencode" "$LINK_DIR/opencode"
  fi
fi

# Interactive shells in this VM
if [[ -f "$HOME/.bashrc" ]] && ! grep -qF '.opencode/bin' "$HOME/.bashrc"; then
  printf '\n# OpenCode harness (ACP agent)\nexport PATH="$HOME/.opencode/bin:$PATH"\n' >> "$HOME/.bashrc"
fi

export PATH="$BIN_DIR:$PATH"
hash -r || true
echo "InstallOpenCode: $(command -v opencode) -> $(opencode --version)"
opencode acp --help >/dev/null
echo "InstallOpenCode: ACP subcommand OK"

# OpenCode Console service account (Cloud Agents inject oc_service_account).
# Also accept oc_service_settings / OPENCODE_API_KEY aliases.
KEY="${OPENCODE_API_KEY:-${oc_service_account:-${oc_service_settings:-}}}"
if [[ -n "${KEY}" ]]; then
  export OPENCODE_API_KEY="${KEY}"
  export OPENCODE_DISABLE_FREE_MODELS=1
  # Background service keeps its own env; ACP/standalone inherit the process env.
  opencode service set env OPENCODE_API_KEY "${KEY}" >/dev/null
  opencode service set env OPENCODE_DISABLE_FREE_MODELS 1 >/dev/null
  echo "InstallOpenCode: OpenCode Console service account wired (OPENCODE_API_KEY)"
else
  echo "InstallOpenCode: no service-account secret present; DeepSeek needs OPENCODE_API_KEY"
fi
