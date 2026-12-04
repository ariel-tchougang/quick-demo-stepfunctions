#!/usr/bin/env bash
# Deploys one demo, or all three. Run it again after a change: it only updates what changed.
#
#   bash deploy.sh --demo saga
#   bash deploy.sh --demo approval --email you@example.com
#   bash deploy.sh --demo all --email you@example.com
#   Other options: --region (default eu-central-1), --profile
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
DEMO=''
EMAIL=''
while [ $# -gt 0 ]; do
  case "$1" in
    --demo) need "$@"; DEMO=$2; shift 2 ;;
    --email) need "$@"; EMAIL=$2; shift 2 ;;
    --region) need "$@"; REGION=$2; shift 2 ;;
    --profile) need "$@"; PROFILE_NAME=$2; shift 2 ;;
    -h | --help) sed -n '2,8s/^# \{0,1\}//p' scripts/deploy.sh; exit 0 ;;
    *) die "Unknown option: $1" ;;
  esac
done
case "$DEMO" in
  approval | saga | retry) DEMOS=("$DEMO") ;;
  all) DEMOS=(approval saga retry) ;;
  *) die 'Use --demo approval, saga, retry or all.' ;;
esac
# Checked before anything is deployed
if [[ " ${DEMOS[*]} " == *' approval '* ]] && [ -z "$EMAIL" ]; then
  die 'The approval demo sends an e-mail: add --email you@example.com'
fi
start

for demo in "${DEMOS[@]}"; do
  folder=$(demo_folder "$demo")
  stack=$(stack_name "$demo")
  params=()
  if [ "$demo" = approval ]; then params=(--parameter-overrides "ApproverEmail=$EMAIL"); fi

  printf '\n== Deploying %s (%s) in %s\n' "$stack" "$folder" "$REGION"
  # No "sam build" needed: the functions use only the AWS SDK, which Lambda provides
  sam_cli deploy --template-file "$folder/template.yaml" --stack-name "$stack" \
    --capabilities CAPABILITY_IAM --resolve-s3 --no-confirm-changeset --no-fail-on-empty-changeset \
    ${params[@]+"${params[@]}"} "${AWS_ARGS[@]}" || die "Deploying $stack failed."
done

printf '\nDone.\n'
if [[ " ${DEMOS[*]} " == *' approval '* ]]; then
  echo "Approval demo: open the e-mail \"AWS Notification - Subscription Confirmation\" sent to $EMAIL"
  echo 'and click "Confirm subscription". Without this, no approval e-mail arrives.'
fi
