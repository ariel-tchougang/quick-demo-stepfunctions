# Démo 2 : saga avec compensation (10 min)

*English version: [README.md](README.md)*

**L'histoire :** un site de voyage réserve un séjour en trois étapes : un vol, un hôtel, une voiture. Si la voiture ne peut pas être réservée, le client ne doit pas garder un vol et un hôtel dont il ne veut pas. Le workflow **annule donc ce qu'il a déjà réservé, dans l'ordre inverse**. C'est ce qu'on appelle une **saga**, et les étapes d'annulation sont la **compensation**.

```
ReserveFlight --> ReserveHotel --> ReserveCar --> TripConfirmed
     |                 |               |
     |                 |               +-- échec --> CancelHotel --> CancelFlight --> BookingFailed
     |                 +-- échec -------------------------------->  CancelFlight --> BookingFailed
     +-- échec ---------------------------------------------------------------------> BookingFailed
```

- **Vol et hôtel :** le workflow écrit **lui-même** dans DynamoDB, sans fonction Lambda (intégration directe).
- **Voiture :** une fonction Lambda joue le rôle de l'API d'un loueur de voitures.
- **Les annulations réessaient souvent :** une annulation qui échoue est le pire cas, car le client paierait pour rien.

## Fichiers

| Fichier | Rôle |
|---|---|
| [statemachine/trip_booking.asl.json](statemachine/trip_booking.asl.json) | Le workflow |
| [src/car_rental/app.py](src/car_rental/app.py) | La fausse API du loueur de voitures |
| [template.yaml](template.yaml) | Tout ce qui précède, plus la table `Bookings` |
| `events/happy-path.json` | Tout fonctionne |
| `events/car-failure.json` | `simulateCarFailure` : la fonction voiture échoue |
| `events/hotel-failure.json` | `simulateHotelFailure` : la réservation d'hôtel échoue |

## Avant le cours

```powershell
.\deploy.ps1 -Demo saga
```

## Étapes

Les commandes se lancent dans le dossier `scripts`. En bash : `bash start.sh --demo saga --event happy-path`, etc. Après chaque exécution, le script affiche la table `Bookings`.

### 1. Montrer le workflow (2 min)
Console > **Step Functions** > `sfn-demo-saga-trip-booking` > onglet **Definition**.
- Le chemin d'annulation est **visible** dans le graphe : pas besoin de lire du code pour savoir ce qui se passe en cas d'échec.
- Cliquez sur `ReserveFlight` : c'est un `PutItem` DynamoDB, sans fonction Lambda entre les deux.

### 2. Tout fonctionne (2 min)
```powershell
.\start.ps1 -Demo saga -Event happy-path
```
Statut `SUCCEEDED`. La table montre `TRIP-100` : vol, hôtel et voiture `BOOKED`.

### 3. La voiture échoue (3 min)
```powershell
.\start.ps1 -Demo saga -Event car-failure
```
**L'effet recherché :** `simulateCarFailure` fait lever une `CarUnavailableError` à la fonction voiture, comme le ferait un vrai loueur qui n'a plus de voiture.

- **Ce qu'on voit :** statut `FAILED`, et `TRIP-200` a son vol et son hôtel `CANCELLED`, et pas de voiture.
- **Dans la console :** ouvrez l'exécution (le script a affiché le lien). Le graphe montre `ReserveCar` en rouge, puis `CancelHotel` et `CancelFlight`. L'onglet *Events* donne l'erreur et son message.

💬 *`FAILED` est voulu : le voyage n'est pas réservé, celui qui l'a demandé doit le savoir. Les annulations ont fait leur travail.*

### 4. L'hôtel échoue (2 min)
```powershell
.\start.ps1 -Demo saga -Event hotel-failure
```
**L'effet recherché :** `simulateHotelFailure` fait échouer l'écriture DynamoDB de l'hôtel sur une condition. C'est une vraie erreur DynamoDB (`ConditionalCheckFailedException`), pas une erreur simulée.

`TRIP-300` : seul le vol est `CANCELLED`. 💬 *Le workflow n'annule que ce qui a été réservé.*

### Table attendue à la fin

| Voyage | FLIGHT | HOTEL | CAR |
|---|---|---|---|
| TRIP-100 | BOOKED | BOOKED | BOOKED |
| TRIP-200 | CANCELLED | CANCELLED | (aucune) |
| TRIP-300 | CANCELLED | (aucun) | (aucune) |

Relancer un fichier d'entrée donne les mêmes lignes : même voyage, mêmes clés.

## Messages clés

- **Variables** (`Assign`) : le voyage est enregistré une fois au départ (`$tripId`, `$trip`), et toutes les étapes suivantes peuvent le lire. Plus besoin de faire passer tout l'état d'une étape à l'autre.
- **Pour aller plus loin :** *Redrive* relance une exécution échouée à partir de l'étape en échec, au lieu de tout reprendre.

## Si votre public connaît Azure

Dans Durable Functions, une saga est un try/catch dans le code de l'orchestrateur. Ici, le chemin d'annulation est dans le graphe, ce qui aide pour l'audit et l'exploitation.

## À vérifier pendant la répétition

L'échec de l'hôtel utilise la condition `:simulateFailure = :false`, qui compare deux valeurs. DynamoDB Local et l'AWS Emulator l'acceptent, mais la documentation DynamoDB ne montre que des conditions sur des attributs. Vérifiez que l'étape 4 donne bien `ConditionalCheckFailedException` sur AWS.
