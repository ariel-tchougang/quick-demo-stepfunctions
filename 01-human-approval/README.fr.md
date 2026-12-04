# Démo 1 : approbation humaine (10 min)

*English version: [README.md](README.md)*

**L'histoire :** un salarié demande le remboursement d'une dépense. Jusqu'à 100 EUR, elle est approuvée tout de suite. Au-delà, un manager reçoit un e-mail et décide en un clic. Le workflow attend ce clic.

```
CheckAmount --(100 EUR ou moins)--> AutoApproved
     |
     +--> RequestApproval : envoie l'e-mail, puis se met en pause
              |-- le manager approuve --> Approved
              |-- le manager refuse   --> Rejected (l'exécution réussit quand même)
              +-- pas de réponse en 15 min --> ApprovalTimedOut (l'exécution échoue)
```

**Comment marche la pause :** Step Functions donne un code à usage unique, le **task token**, à la fonction qui envoie l'e-mail. Ce token est dans les liens. L'exécution reste en pause jusqu'à ce que quelqu'un renvoie le token avec une décision (`SendTaskSuccess` ou `SendTaskFailure`).

## Fichiers

| Fichier | Rôle |
|---|---|
| [statemachine/expense_approval.asl.json](statemachine/expense_approval.asl.json) | Le workflow |
| [src/request_approval/app.py](src/request_approval/app.py) | Envoie l'e-mail avec les deux liens (approuver, refuser) |
| [src/handle_approval/app.py](src/handle_approval/app.py) | La page derrière les liens : demande une confirmation, puis envoie la décision |
| [template.yaml](template.yaml) | Tout ce qui précède, plus le topic SNS et l'API API Gateway |
| `events/small-expense.json`, `events/large-expense.json` | 45 EUR et 2 500 EUR |

## Avant le cours

```powershell
.\deploy.ps1 -Demo approval -Email vous@exemple.com
```

Puis **confirmez l'abonnement SNS** dans l'e-mail reçu. Gardez votre messagerie ouverte pendant la démo.

## Étapes

Les commandes se lancent dans le dossier `scripts`. En bash : `bash start.sh --demo approval --event small-expense`, etc.

### 1. Montrer le workflow (1 min)
Console > **Step Functions** > `sfn-demo-approval-expense-approval` > onglet **Definition**. Cliquez sur `CheckAmount` : la règle des 100 EUR est là, sans code.

### 2. Une petite dépense (1 min)
```powershell
.\start.ps1 -Demo approval -Event small-expense
```
Statut `SUCCEEDED`, décision `AUTO_APPROVED`. Personne n'a eu à intervenir.

### 3. Une grosse dépense : le workflow attend (2 min)
```powershell
.\start.ps1 -Demo approval -Event large-expense
```
Le script indique que l'exécution attend. Ouvrez le lien vers la console qu'il a affiché : `RequestApproval` est **en cours**.

💬 *Rien ne tourne pendant l'attente, et l'attente ne coûte rien : un workflow Standard est facturé à l'étape, pas au temps. Il pourrait attendre jusqu'à un an.*

L'e-mail arrive : *[Approval] EXP-002 - 2500 EUR*.

### 4. Approuver (2 min)
Cliquez sur le lien **APPROVE**. Une page demande de confirmer : cliquez sur **Approve**. La page affiche « Decision saved ».

Actualisez la console : l'exécution a **réussi**. Sa sortie donne la décision, l'heure et l'adresse IP de l'approbateur.

💬 *Pourquoi une page de confirmation ? Certaines messageries (Microsoft Defender Safe Links, par exemple) ouvrent chaque lien pour le vérifier. Si ouvrir le lien suffisait à approuver, c'est le robot qui approuverait.*

### 5. Réutiliser le même lien (1 min)
Cliquez de nouveau sur **APPROVE** dans le même e-mail. La page s'ouvre encore : l'ouvrir ne change rien. Cliquez sur **Approve** : « Link expired ».

💬 *Un token ne sert qu'une fois. Personne ne peut approuver deux fois, ni approuver une demande déjà close.*

### 6. Refuser (2 min)
Lancez une nouvelle grosse dépense (étape 3), puis cliquez sur **REJECT** et confirmez.

L'exécution **réussit** avec la décision `REJECTED`. 💬 *Un refus est une réponse normale, pas une erreur. Le workflow le traite comme n'importe quel autre résultat.*

### 7. En option : personne ne répond
Lancez une grosse dépense sans cliquer. Après 15 minutes, l'exécution échoue avec `ApprovalTimedOut`. Lancez-la avant la pause, et montrez-la après.

## Si votre public connaît Azure

- C'est la même idée que `WaitForExternalEvent` dans Durable Functions, sans code d'orchestrateur à écrire et sans ses règles de replay.
- La limite de 15 minutes est le `TimeoutSeconds` du workflow. Pour une vraie approbation, on attendrait des jours, avec des relances.

## Dépannage

| Symptôme | Cause probable |
|---|---|
| Pas d'e-mail | L'abonnement SNS n'est pas confirmé, ou l'e-mail est dans les spams |
| Page « Invalid link » | La messagerie a coupé le lien : copiez le lien entier dans le navigateur |
| « Link expired » dès le premier clic | Plus de 15 minutes sont passées, ou le lien a déjà servi |
| Statut `FAILED` à l'étape 3 | Ouvrez l'exécution dans la console : l'onglet *Events* donne l'erreur de `RequestApproval` |
