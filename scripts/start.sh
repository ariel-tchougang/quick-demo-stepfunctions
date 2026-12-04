#!/usr/bin/env bash
# Starts an execution with one of the demo's input files, waits for the end, and shows the result.
#
#   bash start.sh --demo saga --event car-failure        # files in 02-saga/events
#   bash start.sh --demo retry --event deterministic     # files in 03-retry-backoff/events
#   bash start.sh --demo approval --event large-expense  # files in 01-human-approval/events
#   Other options: --region (default eu-central-1), --profile
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
DEMO=''
EVENT=''
while [ $# -gt 0 ]; do
  case "$1" in
    --demo) need "$@"; DEMO=$2; shift 2 ;;
    --event) need "$@"; EVENT=$2; shift 2 ;;
    --region) need "$@"; REGION=$2; shift 2 ;;
    --profile) need "$@"; PROFILE_NAME=$2; shift 2 ;;
    -h | --help) sed -n '2,8s/^# \{0,1\}//p' scripts/start.sh; exit 0 ;;
    *) die "Unknown option: $1" ;;
  esac
done
[ -n "$DEMO" ] || die 'Use --demo approval, saga or retry.'
folder=$(demo_folder "$DEMO")
file="$folder/events/${EVENT%.json}.json"
if [ -z "$EVENT" ] || [ ! -f "$file" ]; then
  die "Use --event with one of: $(cd "$folder/events" && ls -- *.json | sed 's/\.json$//' | tr '\n' ' ')"
fi
start

stack=$(stack_name "$DEMO")
machine=$(stack_output "$stack" StateMachineArn)
execution=$(aws stepfunctions start-execution --state-machine-arn "$machine" --input "file://$file" \
  --query executionArn --output text "${AWS_ARGS[@]}" | tr -d '\r') || die 'Starting the execution failed.'
echo "Started: $EVENT"
echo "Console: https://$REGION.console.aws.amazon.com/states/home?region=$REGION#/v2/executions/details/$execution"

# A request for approval waits for a human: no point waiting here
if [ "$DEMO" = approval ]; then wait=10; else wait=120; fi
status='RUNNING'
for ((waited = 0; waited < wait; waited += 2)); do
  sleep 2
  status=$(aws stepfunctions describe-execution --execution-arn "$execution" --query status \
    --output text "${AWS_ARGS[@]}" | tr -d '\r')
  [ "$status" = RUNNING ] || break
done

echo "Status: $status"
case "$status" in
  SUCCEEDED)
    aws stepfunctions describe-execution --execution-arn "$execution" --query output --output text "${AWS_ARGS[@]}" ;;
  RUNNING)
    if [ "$DEMO" = approval ]; then
      echo 'The execution is waiting for a decision: open the approval e-mail.'
    else
      echo 'Still running: follow it in the console.'
    fi ;;
  *)
    aws stepfunctions describe-execution --execution-arn "$execution" --query '[error, cause]' \
      --output text "${AWS_ARGS[@]}" ;;
esac

if [ "$DEMO" = saga ]; then
  table=$(stack_output "$stack" BookingsTableName)
  printf '\nBookings table:\n'
  aws dynamodb scan --table-name "$table" --output table "${AWS_ARGS[@]}" \
    --query 'sort_by(Items, &tripId.S)[].[tripId.S, service.S, status.S]'
fi
