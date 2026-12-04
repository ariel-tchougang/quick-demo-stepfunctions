"""Sends the approval e-mail. The task token is inside the two links."""
import os
import urllib.parse

import boto3

sns = boto3.client("sns")

TOPIC_ARN = os.environ["TOPIC_ARN"]
APPROVAL_URL = os.environ["APPROVAL_URL"]


def _link(action, token):
    query = urllib.parse.urlencode({"action": action, "token": token})
    return f"{APPROVAL_URL}?{query}"


def handler(event, context):
    token = event["taskToken"]
    req = event["request"]

    message = f"""New expense request to review

Request    : {req.get('requestId')}
Requester  : {req.get('requester')}
Amount     : {req.get('amount')} EUR
Reason     : {req.get('description')}
Execution  : {event.get('executionName')}

APPROVE:
{_link('approve', token)}

REJECT:
{_link('reject', token)}

(Each link opens a confirmation page. The links expire after 15 minutes.)
"""
    # SNS e-mail subjects: ASCII only, 100 characters at most
    subject = f"[Approval] {req.get('requestId')} - {req.get('amount')} EUR"[:100]

    sns.publish(TopicArn=TOPIC_ARN, Subject=subject, Message=message)
    # Step Functions ignores this return value: only the callback moves the workflow on
    return {"notified": True}
