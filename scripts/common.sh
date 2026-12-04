# Shared by the other scripts (sourced, not run). Reads nothing and changes nothing by itself.
# Works with bash on Linux, macOS, AWS CloudShell and Git Bash (Windows).
# shellcheck shell=bash
set -euo pipefail
export AWS_PAGER=''

REGION='eu-central-1'
PROFILE_NAME=''

# All paths are relative to the quick-demo-stepfunctions folder
cd "$(dirname "${BASH_SOURCE[0]}")/.."

die() { echo "ERROR: $*" >&2; exit 1; }
need() { [ $# -ge 2 ] || die "$1 needs a value. See --help."; }

# approval, saga, retry -> folder of the demo
demo_folder() {
  case "$1" in
    approval) echo '01-human-approval' ;;
    saga) echo '02-saga' ;;
    retry) echo '03-retry-backoff' ;;
    *) die "Unknown demo: $1. Use approval, saga or retry." ;;
  esac
}
stack_name() { echo "sfn-demo-$1"; }

# Call once, after the options are read
start() {
  AWS_ARGS=(--region "$REGION")
  if [ -n "$PROFILE_NAME" ]; then AWS_ARGS+=(--profile "$PROFILE_NAME"); fi
}

# On Windows, SAM is installed as sam.cmd
sam_cli() {
  if command -v sam >/dev/null 2>&1; then sam "$@"; else sam.cmd "$@"; fi
}

# stack_output <stack> <output key>: prints one output of a stack
stack_output() {
  local value
  value=$(aws cloudformation describe-stacks --stack-name "$1" --output text "${AWS_ARGS[@]}" \
    --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue" | tr -d '\r') ||
    die "Reading the stack $1 failed. Is the demo deployed in $REGION?"
  [ -n "$value" ] && [ "$value" != 'None' ] || die "The stack $1 has no output named $2."
  printf '%s' "$value"
}
