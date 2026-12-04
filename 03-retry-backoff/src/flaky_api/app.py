"""Pretends to be an unreliable partner API.

The Step Functions state sends `attempt` ($states.context.State.RetryCount), so the demo
can be predictable: "fail N times, then succeed".

Modes (the `mode` field of the execution input):
  random        : fails with the probability `failureRate` (0.5 by default)
  deterministic : TransientError while attempt < failTimes
  throttle      : ThrottledError while attempt < failTimes
  slow          : sleeps `sleepSeconds` while attempt < failTimes -> States.Timeout
  fatal         : InvalidRequestError (never retried)
"""
import json
import random
import time


class TransientError(Exception):
    """503 or network error: worth retrying."""


class ThrottledError(Exception):
    """429: worth retrying, but more slowly."""


class InvalidRequestError(Exception):
    """400: retrying would not help."""


def handler(event, context):
    attempt = int(event.get("attempt", 0))
    cfg = event.get("config") or {}
    mode = cfg.get("mode", "random")
    fail_times = int(cfg.get("failTimes", 3))

    print(json.dumps({"attempt": attempt + 1, "mode": mode}))

    if mode == "fatal":
        raise InvalidRequestError("400 Bad Request: invalid 'currency' parameter")

    if mode == "deterministic" and attempt < fail_times:
        raise TransientError(f"503 Service Unavailable (attempt {attempt + 1})")

    if mode == "throttle" and attempt < fail_times:
        raise ThrottledError(f"429 Too Many Requests (attempt {attempt + 1})")

    if mode == "slow" and attempt < fail_times:
        time.sleep(float(cfg.get("sleepSeconds", 15)))

    if mode == "random" and random.random() < float(cfg.get("failureRate", 0.5)):
        raise TransientError(f"503 Service Unavailable (attempt {attempt + 1})")

    return {
        "source": "partner-api",
        "attempts": attempt + 1,
        "data": {"rate": round(1.08 + random.uniform(-0.01, 0.01), 4)},
    }
