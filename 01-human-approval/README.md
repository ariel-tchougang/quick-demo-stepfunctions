# Demo 1: Human Approval (10 min)

*Version française : [README.fr.md](README.fr.md)*

**Story:** an employee asks to be paid back for an expense. Up to 100 EUR, it is approved at once. Above that, a manager gets an e-mail and decides with one click. The workflow waits for that click.

```
CheckAmount --(100 EUR or less)--> AutoApproved
     |
     +--> RequestApproval: sends the e-mail, then pauses
              |-- the manager approves --> Approved
              |-- the manager rejects  --> Rejected (the execution still succeeds)
              +-- no answer in 15 min  --> ApprovalTimedOut (the execution fails)
```

**How the pause works:** Step Functions gives a one-time code, the **task token**, to the function that sends the e-mail. The token is inside the links. The execution stays paused until someone sends the token back with a decision (`SendTaskSuccess` or `SendTaskFailure`).

## Files

| File | Role |
|---|---|
| [statemachine/expense_approval.asl.json](statemachine/expense_approval.asl.json) | The workflow |
| [src/request_approval/app.py](src/request_approval/app.py) | Sends the e-mail with the two links (approve, reject) |
| [src/handle_approval/app.py](src/handle_approval/app.py) | The page behind the links: asks for confirmation, then sends the decision |
| [template.yaml](template.yaml) | Everything above, plus the SNS topic and the API Gateway API |
| `events/small-expense.json`, `events/large-expense.json` | 45 EUR and 2,500 EUR |

## Before Class

```powershell
.\deploy.ps1 -Demo approval -Email you@example.com
```

Then **confirm the SNS subscription** in the e-mail you receive. Keep your mailbox open during the demo.

## Steps

The commands run in the `scripts` folder. In bash: `bash start.sh --demo approval --event small-expense`, and so on.

### 1. Show the workflow (1 min)
Console > **Step Functions** > `sfn-demo-approval-expense-approval` > **Definition** tab. Click `CheckAmount`: the 100 EUR rule is right there, with no code.

### 2. A small expense (1 min)
```powershell
.\start.ps1 -Demo approval -Event small-expense
```
Status `SUCCEEDED`, decision `AUTO_APPROVED`. Nobody had to do anything.

### 3. A large expense: the workflow waits (2 min)
```powershell
.\start.ps1 -Demo approval -Event large-expense
```
The script says the execution is waiting. Open the console link it printed: `RequestApproval` is **in progress**.

💬 *Nothing runs while it waits, and you pay nothing for the wait: a Standard workflow is billed by step, not by time. It could wait up to a year.*

The e-mail arrives: *[Approval] EXP-002 - 2500 EUR*.

### 4. Approve (2 min)
Click the **APPROVE** link. A page asks you to confirm: click **Approve**. The page says "Decision saved".

Refresh the console: the execution has **succeeded**. Its output shows the decision, the time and the approver's IP address.

💬 *Why a confirmation page? Some mail systems (Microsoft Defender Safe Links, for example) open every link to check it. If opening the link approved the request, the robot would approve it.*

### 5. Use the same link again (1 min)
Click **APPROVE** again in the same e-mail. The page opens again: opening it changes nothing. Click **Approve**: "Link expired".

💬 *A token works once. Nobody can approve twice, or approve a request that is already closed.*

### 6. Reject (2 min)
Start a new large expense (step 3), then click **REJECT** and confirm.

The execution **succeeds** with the decision `REJECTED`. 💬 *A rejection is a normal answer, not an error. The workflow handles it like any other result.*

### 7. Optional: nobody answers
Start a large expense and don't click. After 15 minutes, the execution fails with `ApprovalTimedOut`. Start it before the break, and show it after.

## If Your Audience Knows Azure

- It is the same idea as `WaitForExternalEvent` in Durable Functions, without orchestrator code to write and without its replay rules.
- The 15-minute limit is `TimeoutSeconds` in the workflow. For a real approval, you'd wait days, and send reminders.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| No e-mail | The SNS subscription isn't confirmed, or the e-mail is in spam |
| "Invalid link" page | The mail program cut the link: copy the whole link into the browser |
| "Link expired" at the first click | More than 15 minutes went by, or the link was already used |
| Status `FAILED` at step 3 | Open the execution in the console: the *Events* tab gives the error of `RequestApproval` |
