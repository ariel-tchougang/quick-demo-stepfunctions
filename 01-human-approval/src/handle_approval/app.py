"""Shows a confirmation page (GET), then sends the decision to Step Functions (POST).

Why not approve directly on the GET? Mail link scanners (Microsoft Defender Safe Links
and others) open the links in e-mails: a GET that approves would approve by itself.
"""
import base64
import html
import json
import urllib.parse
from datetime import datetime, timezone

import boto3

sfn = boto3.client("stepfunctions")

LABELS = {"approve": "Approve", "reject": "Reject"}


def _page(status, title, body):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "text/html; charset=utf-8"},
        "body": f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<style>
 body{{font-family:system-ui,sans-serif;max-width:32rem;margin:4rem auto;padding:0 1rem;color:#16191f}}
 button{{font-size:1.1rem;padding:.7rem 1.4rem;border:0;border-radius:.4rem;cursor:pointer;color:#fff}}
 .approve{{background:#1d8102}} .reject{{background:#d13212}}
</style></head>
<body><h1>{html.escape(title)}</h1>{body}</body></html>""",
    }


def _params(event):
    if event.get("httpMethod") == "POST":
        raw = event.get("body") or ""
        if event.get("isBase64Encoded"):
            raw = base64.b64decode(raw).decode("utf-8")
        return dict(urllib.parse.parse_qsl(raw))
    return event.get("queryStringParameters") or {}


def handler(event, context):
    params = _params(event)
    action = params.get("action")
    token = params.get("token")

    if action not in LABELS or not token:
        return _page(400, "Invalid link", "<p>Some information is missing from the link.</p>")

    # GET: only show the page. Nothing changes until the approver clicks the button.
    if event.get("httpMethod") == "GET":
        form = f"""<p>Confirm your decision: <strong>{LABELS[action]}</strong>?</p>
<form method="post">
  <input type="hidden" name="action" value="{html.escape(action)}">
  <input type="hidden" name="token" value="{html.escape(token)}">
  <button class="{action}" type="submit">{LABELS[action]}</button>
</form>"""
        return _page(200, "Expense request", form)

    # POST: send the decision. The paused execution starts again.
    source_ip = event.get("requestContext", {}).get("identity", {}).get("sourceIp")
    try:
        if action == "approve":
            sfn.send_task_success(
                taskToken=token,
                output=json.dumps({
                    "approved": True,
                    "decidedAt": datetime.now(timezone.utc).isoformat(),
                    "sourceIp": source_ip,
                }),
            )
        else:
            sfn.send_task_failure(
                taskToken=token,
                error="RequestRejected",
                cause=f"Rejected by the approver ({source_ip})",
            )
    except (sfn.exceptions.TaskTimedOut,
            sfn.exceptions.TaskDoesNotExist,
            sfn.exceptions.InvalidToken):
        # A token works only once, and only while the execution waits
        return _page(410, "Link expired",
                     "<p>This request was already handled, or the time to answer is over.</p>")

    return _page(200, "Decision saved",
                 f"<p>Request: <strong>{LABELS[action].lower()}d</strong>. "
                 "The workflow has started again.</p>")
