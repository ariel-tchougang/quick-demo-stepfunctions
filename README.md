# Quick Demos: AWS Step Functions

*Version française : [README.fr.md](README.fr.md)*

Three short demos. Each one shows a pattern that is hard to build by hand, and easy with Step Functions.

| Demo | Story | Pattern | Time |
|---|---|---|---|
| [01-human-approval](01-human-approval/README.md) | An expense over 100 EUR waits for a manager to click a link in an e-mail | Pause and wait for a human (callback) | 10 min |
| [02-saga](02-saga/README.md) | A trip needs a flight, a hotel and a car. If one fails, cancel the others | Saga with compensation | 10 min |
| [03-retry-backoff](03-retry-backoff/README.md) | A partner's exchange-rate API sometimes fails | Retry, backoff, jitter, fallback | 10 min |

The state machines use **JSONata** and **variables** (`Assign`), the modern way to write them (not JSONPath).

**Status:** tested on a PC with the AWS Emulator (Docker), not yet on AWS. **Rehearse on AWS before class.** See [What was tested](#what-was-tested).

## Before Class

You need the **AWS CLI** and the **SAM CLI**. No Python is needed on your PC: the functions use only the AWS SDK, which Lambda already has.

In PowerShell:

```powershell
cd C:\temp\aws-demos\quick-demo-stepfunctions\scripts
aws sts get-caller-identity                       # the right account?
.\deploy.ps1 -Demo all -Email you@example.com     # about 3 minutes per demo
```

**Git Bash, Linux or CloudShell:** use `bash deploy.sh --demo all --email you@example.com` in the same folder.

- **Approval demo:** you get an e-mail *AWS Notification - Subscription Confirmation*. Click **Confirm subscription**, or no approval e-mail will arrive.
- **Another Region:** add `-Region eu-west-3` (or `--region eu-west-3`) to **every** script. Default: eu-central-1.
- **An AWS profile:** add `-AwsProfile my-profile` (or `--profile my-profile`).
- **PowerShell refuses the scripts:** run `Set-ExecutionPolicy -Scope Process Bypass` first.
- **Only one demo:** use `-Demo approval`, `saga` or `retry`. Only the approval demo needs `-Email`.

## Scripts

| Script | What it does |
|---|---|
| `deploy.ps1` / `deploy.sh` | Deploys one demo, or all three, with SAM. Run it again after a change |
| `start.ps1` / `start.sh` | Starts an execution with an input file, waits for the end, and shows the result and a console link |
| `cleanup.ps1` / `cleanup.sh` | Deletes one demo, or all three, and their Lambda logs |

Example: `.\start.ps1 -Demo saga -Event car-failure`. Without `-Event`, the script lists the input files.

The stacks are named `sfn-demo-approval`, `sfn-demo-saga` and `sfn-demo-retry`.

## Cost and Cleanup

A few cents at most. Step Functions has a free tier of 4,000 state transitions a month, and each demo uses a few dozen.

```powershell
.\cleanup.ps1 -Demo all
```

The cleanup leaves the `aws-sam-cli-managed-default` stack on purpose: SAM keeps its files there, and other projects may use it.

## What Was Tested

On a PC, with the [AWS Emulator](https://docs.aws.amazon.com/emulator/) in Docker:

- the three demos, deployed with `deploy.ps1` and `deploy.sh`;
- every input file, with `start.ps1` and `start.sh`: the results match the READMEs;
- the approval page: confirm, reject, reuse a link ("Link expired"), broken link;
- `cleanup.ps1` and `cleanup.sh`: no stack and no log group left.

**Check when you rehearse on AWS.** The emulator can't show these:

- the e-mail (SNS) and the link through API Gateway: the test called the approval function directly;
- the real wait times between retries;
- the 15-minute timeout of the approval demo.

The emulator can't read a state machine definition from a file uploaded by SAM. For the test only, the definitions were copied into the templates. The files here are unchanged.
