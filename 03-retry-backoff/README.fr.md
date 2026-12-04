# Démo 3 : retry, backoff, jitter et solution de repli (10 min)

*English version: [README.md](README.md)*

**L'histoire :** une boutique en ligne affiche ses prix en dollars. Elle obtient le taux de change auprès de l'API d'un partenaire, qui échoue de temps en temps. La plupart des échecs disparaissent si on réessaie un peu plus tard. Pas tous. Et si le partenaire reste en panne, la boutique préfère afficher le taux d'hier plutôt qu'une page d'erreur.

Une seule étape, `CallPartnerApi`, et une réponse différente pour chaque type d'erreur :

| Erreur | Nouveaux essais | Si tous échouent |
|---|---|---|
| `TransientError` (503) ou `States.Timeout` | 5, avec des attentes d'au plus 1, 2, 4, 8, 8 s, de durée aléatoire | `UseCachedValue` : le taux en cache |
| `ThrottledError` (429 : « trop de requêtes ») | 3, avec des attentes de 5, 7,5, 11,25 s | `UseCachedValue` |
| `InvalidRequestError` (400) | Aucun : réessayer ne servirait à rien | `PermanentFailure`, tout de suite |

- **Backoff :** chaque attente est deux fois plus longue que la précédente, jusqu'à 8 s.
- **Jitter :** chaque attente a une durée aléatoire, entre 0 et cette limite. Si mille exécutions échouent au même moment, elles ne réessaient pas toutes au même moment.

La fonction reçoit `attempt` (`$states.context.State.RetryCount`) : elle peut donc « échouer 3 fois, puis réussir ». La démo devient prévisible.

## Fichiers

| Fichier | Rôle |
|---|---|
| [statemachine/partner_api.asl.json](statemachine/partner_api.asl.json) | Le workflow : les règles sont dans `Retry` et `Catch` |
| [src/flaky_api/app.py](src/flaky_api/app.py) | La fausse API du partenaire, qui échoue comme l'entrée le demande |
| [template.yaml](template.yaml) | Tout ce qui précède |
| `events/*.json` | Un fichier par comportement (voir les étapes) |

## Avant le cours

```powershell
.\deploy.ps1 -Demo retry
```

## Étapes

Les commandes se lancent dans le dossier `scripts`. En bash : `bash start.sh --demo retry --event deterministic`, etc.

### 1. Montrer les règles (2 min)
Console > **Step Functions** > `sfn-demo-retry-partner-api` > onglet **Definition**. Montrez `Retry` et `Catch` dans `CallPartnerApi` : toute la politique tient en quelques lignes de réglages, sans code.

### 2. Échoue 3 fois, puis réussit (2 min)
```powershell
.\start.ps1 -Demo retry -Event deterministic
```
Statut `SUCCEEDED`, `"attempts": 4`. Ouvrez l'exécution, onglet *Events* : regardez le temps entre `TaskFailed` et le `TaskScheduled` suivant. Les attentes grandissent, et elles sont aléatoires.

### 3. Échoue à chaque fois (2 min)
```powershell
.\start.ps1 -Demo retry -Event exhausted
```
Après 6 tentatives, le workflow prend le taux en cache. Statut `SUCCEEDED`, avec `"degraded": true` et `"source": "cache"`.

💬 *La boutique fonctionne encore, en mode dégradé. La sortie l'indique, on peut donc le surveiller.*

### 4. Une erreur définitive (1 min)
```powershell
.\start.ps1 -Demo retry -Event fatal
```
Statut `FAILED` tout de suite, avec `InvalidRequestError` : aucun nouvel essai. 💬 *Le nom de la classe Python devient le nom de l'erreur dans Step Functions.*

### 5. Trop lent (2 min)
```powershell
.\start.ps1 -Demo retry -Event timeout
```
**L'effet recherché :** le premier appel dort 15 s, mais l'étape n'attend que 10 s (`TimeoutSeconds`). L'étape échoue avec `States.Timeout`, qui est réessayé. Le deuxième appel est rapide : `"attempts": 2`.

💬 *Step Functions arrête d'attendre, mais le premier appel Lambda continue jusqu'au bout, et vous le payez. Un timeout dans le workflow n'arrête pas la fonction.*

### 6. Trop de requêtes (1 min)
```powershell
.\start.ps1 -Demo retry -Event throttle
```
Deux `ThrottledError`, puis un succès : `"attempts": 3`. Les attentes sont plus longues (5 s, puis 7,5 s) et pas aléatoires : une autre règle pour une autre erreur.

### En option : `random`
`-Event random` : échoue 60 % du temps. Lancez-le plusieurs fois : certaines exécutions réussissent après quelques essais, d'autres finissent avec le taux en cache.

## Messages clés

- La politique de retry s'écrit en réglages, et peut changer pour chaque type d'erreur.
- **Chaque nouvel essai est facturé comme une transition d'état de plus** (workflows Standard). Réessayer coûte peu, mais pas rien.

## Si votre public connaît Azure

C'est comme la politique de retry d'une action Logic Apps, ou une politique Polly en .NET, mais écrite en réglages dans le workflow, avec une règle par type d'erreur.

## Dépannage

| Symptôme | Cause probable |
|---|---|
| `timeout` prend plus d'une minute | Normal au démarrage à froid : le premier appel attend 10 s, puis le nouvel essai démarre un nouvel environnement Lambda |
| `random` donne un résultat différent à chaque fois | C'est son but |
