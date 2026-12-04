#!/usr/bin/env bash
# Deletes one demo, or all three: the stack (and the table with its data), then the Lambda logs.
#
#   bash cleanup.sh --demo saga
#   bash cleanup.sh --demo all
#   Other options: --region (default eu-central-1), --profile
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
DEMO=''
while [ $# -gt 0 ]; do
  case "$1" in
    --demo) need "$@"; DEMO=$2; shift 2 ;;
    --region) need "$@"; REGION=$2; shift 2 ;;
    --profile) need "$@"; PROFILE_NAME=$2; shift 2 ;;
    -h | --help) sed -n '2,6s/^# \{0,1\}//p' scripts/cleanup.sh; exit 0 ;;
    *) die "Unknown option: $1" ;;
  esac
done
case "$DEMO" in
  approval | saga | retry) DEMOS=("$DEMO") ;;
  all) DEMOS=(approval saga retry) ;;
  *) die 'Use --demo approval, saga, retry or all.' ;;
esac
start

failed=0
for demo in "${DEMOS[@]}"; do
  stack=$(stack_name "$demo")
  printf '\n== Deleting %s in %s\n' "$stack" "$REGION"
  sam_cli delete --stack-name "$stack" --no-prompts "${AWS_ARGS[@]}" || { failed=1; continue; }

  # Lambda creates its log groups itself, so the stack doesn't delete them
  groups=$(aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/$stack-" \
    --query 'logGroups[].logGroupName' --output text "${AWS_ARGS[@]}" | tr -d '\r')
  for group in $groups; do
    [ "$group" = None ] && continue
    aws logs delete-log-group --log-group-name "$group" "${AWS_ARGS[@]}" || die "Deleting $group failed."
    echo "Deleted the log group $group"
  done
done
[ "$failed" = 0 ] || die 'At least one stack was not deleted: see above.'
printf '\nDone.\n'
