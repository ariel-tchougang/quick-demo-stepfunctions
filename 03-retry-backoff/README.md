# Demo 3: Retry, Backoff, Jitter and Fallback (10 min)

*Version française : [README.fr.md](README.fr.md)*

**Story:** an online shop shows prices in dollars. It gets the exchange rate from a partner's API, which sometimes fails. Most failures go away if you try again a bit later. Some don't. And if the partner stays down, the shop would rather show yesterday's rate than an error page.

One step, `CallPartnerApi`, and a different answer for each kind of error:

| Error | Retries | If every retry fails |
|---|---|---|
| `TransientError` (503) or `States.Timeout` | 5, with waits of up to 1, 2, 4, 8, 8 s, random length | `UseCachedValue`: the cached rate |
| `ThrottledError` (429: "too many requests") | 3, with waits of 5, 7.5, 11.25 s | `UseCachedValue` |
| `InvalidRequestError` (400) | None: trying again wouldn't help | `PermanentFailure`, at once |

- **Backoff:** each wait is twice as long as the one before, up to 8 s.
- **Jitter:** each wait has a random length, between 0 and that limit. If a thousand executions fail at the same moment, they don't all try again at the same moment.

The function receives `attempt` (`$states.context.State.RetryCount`), so it can "fail 3 times, then succeed". That makes the demo predictable.

## Files

| File | Role |
|---|---|
| [statemachine/partner_api.asl.json](statemachine/partner_api.asl.json) | The workflow: the retry rules are in `Retry` and `Catch` |
| [src/flaky_api/app.py](src/flaky_api/app.py) | The pretend partner API, which fails the way the input asks |
| [template.yaml](template.yaml) | Everything above |
| `events/*.json` | One file per behavior (see the steps) |

## Before Class

```powershell
.\deploy.ps1 -Demo retry
```

## Steps

The commands run in the `scripts` folder. In bash: `bash start.sh --demo retry --event deterministic`, and so on.

### 1. Show the rules (2 min)
Console > **Step Functions** > `sfn-demo-retry-partner-api` > **Definition** tab. Show `Retry` and `Catch` in `CallPartnerApi`: the whole policy is a few lines of settings, not code.

### 2. Fails 3 times, then succeeds (2 min)
```powershell
.\start.ps1 -Demo retry -Event deterministic
```
Status `SUCCEEDED`, `"attempts": 4`. Open the execution, tab *Events*: look at the times between `TaskFailed` and the next `TaskScheduled`. The waits grow, and they are random.

### 3. Fails every time (2 min)
```powershell
.\start.ps1 -Demo retry -Event exhausted
```
After 6 attempts, the workflow uses the cached rate. Status `SUCCEEDED`, with `"degraded": true` and `"source": "cache"`.

💬 *The shop still works, in a degraded mode. The output says so, so you can watch for it.*

### 4. A permanent error (1 min)
```powershell
.\start.ps1 -Demo retry -Event fatal
```
Status `FAILED` at once, with `InvalidRequestError`: no retry. 💬 *The Python class name becomes the Step Functions error name.*

### 5. Too slow (2 min)
```powershell
.\start.ps1 -Demo retry -Event timeout
```
**The effect we're after:** the first call sleeps 15 s, but the step only waits 10 s (`TimeoutSeconds`). The step fails with `States.Timeout`, which is retried. The second call is quick: `"attempts": 2`.

💬 *Step Functions stops waiting, but the first Lambda call keeps running to its end, and you pay for it. A timeout in the workflow doesn't stop the function.*

### 6. Too many requests (1 min)
```powershell
.\start.ps1 -Demo retry -Event throttle
```
Two `ThrottledError`, then success: `"attempts": 3`. The waits are longer (5 s, then 7.5 s) and not random: another rule for another error.

### Optional: `random`
`-Event random`: fails 60% of the time. Run it a few times: some executions succeed after a few retries, others end with the cached rate.

## Key Messages

- The retry policy is written as settings, and can differ for each kind of error.
- **Each retry is billed as one more state transition** (Standard workflows). Retrying is cheap, but not free.

## If Your Audience Knows Azure

It is like the retry policy of a Logic Apps action, or a Polly policy in .NET, but written as settings in the workflow, with one rule per error type.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `timeout` takes more than a minute | Normal on a cold start: the first call waits 10 s, then the retry starts a new Lambda environment |
| `random` gives a different result each time | That's its purpose |
