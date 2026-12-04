"""Pretends to be the API of an outside car rental company."""
import json
import os
from datetime import datetime, timezone

import boto3

table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])


class CarUnavailableError(Exception):
    """Step Functions sees the class name as the error name: CarUnavailableError."""


def handler(event, context):
    trip_id = event["tripId"]

    if event.get("simulateFailure"):
        raise CarUnavailableError(f"No car available for trip {trip_id}")

    booking_ref = f"CAR-{trip_id}"
    table.put_item(Item={
        "tripId": trip_id,
        "service": "CAR",
        "status": "BOOKED",
        "details": json.dumps(event.get("car")),
        "bookingRef": booking_ref,
        "bookedAt": datetime.now(timezone.utc).isoformat(),
    })
    return {"service": "CAR", "bookingRef": booking_ref}
