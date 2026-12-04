# Demo 2: Saga with Compensation (10 min)

*Version française : [README.fr.md](README.fr.md)*

**Story:** a travel site books a trip in three steps: a flight, a hotel, a car. If the car can't be booked, the customer must not keep a flight and a hotel they didn't want. So the workflow **cancels what it already booked, in reverse order**. This is called a **saga**, and the cancel steps are the **compensation**.

```
ReserveFlight --> ReserveHotel --> ReserveCar --> TripConfirmed
     |                 |               |
     |                 |               +-- fails --> CancelHotel --> CancelFlight --> BookingFailed
     |                 +-- fails -------------------------------->  CancelFlight --> BookingFailed
     +-- fails ---------------------------------------------------------------------> BookingFailed
```

- **Flight and hotel:** the workflow writes to DynamoDB **itself**, with no Lambda function (direct integration).
- **Car:** a Lambda function pretends to be a car rental company's API.
- **Cancel steps retry many times:** a cancel step that fails is the worst case, since the customer would pay for nothing.

## Files

| File | Role |
|---|---|
| [statemachine/trip_booking.asl.json](statemachine/trip_booking.asl.json) | The workflow |
| [src/car_rental/app.py](src/car_rental/app.py) | The pretend car rental API |
| [template.yaml](template.yaml) | Everything above, plus the `Bookings` table |
| `events/happy-path.json` | Everything works |
| `events/car-failure.json` | `simulateCarFailure`: the car function fails |
| `events/hotel-failure.json` | `simulateHotelFailure`: the hotel booking fails |

## Before Class

```powershell
.\deploy.ps1 -Demo saga
```

## Steps

The commands run in the `scripts` folder. In bash: `bash start.sh --demo saga --event happy-path`, and so on. After each run, the script shows the `Bookings` table.

### 1. Show the workflow (2 min)
Console > **Step Functions** > `sfn-demo-saga-trip-booking` > **Definition** tab.
- The cancel path is **visible** in the graph: no need to read code to know what happens on failure.
- Click `ReserveFlight`: it is a DynamoDB `PutItem`, with no Lambda function in between.

### 2. Everything works (2 min)
```powershell
.\start.ps1 -Demo saga -Event happy-path
```
Status `SUCCEEDED`. The table shows `TRIP-100`: flight, hotel and car `BOOKED`.

### 3. The car fails (3 min)
```powershell
.\start.ps1 -Demo saga -Event car-failure
```
**The effect we're after:** `simulateCarFailure` makes the car function raise a `CarUnavailableError`, as a real rental company would when it has no car left.

- **What you see:** status `FAILED`, and `TRIP-200` has its flight and hotel `CANCELLED`, and no car.
- **In the console:** open the execution (the script printed the link). The graph shows `ReserveCar` in red, then `CancelHotel` and `CancelFlight`. The *Events* tab shows the error and its message.

💬 *`FAILED` is on purpose: the trip wasn't booked, so whoever asked for it must know. The cancellations did their job.*

### 4. The hotel fails (2 min)
```powershell
.\start.ps1 -Demo saga -Event hotel-failure
```
**The effect we're after:** `simulateHotelFailure` makes the hotel's DynamoDB write fail on a condition. This is a real DynamoDB error (`ConditionalCheckFailedException`), not a fake one.

`TRIP-300`: only the flight is `CANCELLED`. 💬 *The workflow cancels only what was booked.*

### Expected table at the end

| Trip | FLIGHT | HOTEL | CAR |
|---|---|---|---|
| TRIP-100 | BOOKED | BOOKED | BOOKED |
| TRIP-200 | CANCELLED | CANCELLED | (none) |
| TRIP-300 | CANCELLED | (none) | (none) |

Running an input file again gives the same rows: same trip, same keys.

## Key Messages

- **Variables** (`Assign`): the trip is saved once at the start (`$tripId`, `$trip`), and every later step can read it. No more passing the whole state from step to step.
- **Going further:** *Redrive* restarts a failed execution from the step that failed, instead of from the start.

## If Your Audience Knows Azure

In Durable Functions, a saga is a try/catch in the orchestrator code. Here, the cancel path is in the graph, which helps to audit and to run it.

## Check When You Rehearse

The hotel failure uses the condition `:simulateFailure = :false`, which compares two values. DynamoDB Local and the AWS Emulator accept it, but the DynamoDB documentation only shows conditions on attributes. Check that step 4 gives `ConditionalCheckFailedException` on AWS.
