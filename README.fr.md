# Démos rapides : AWS Step Functions

*English version: [README.md](README.md)*

Trois démos courtes. Chacune montre un modèle difficile à construire à la main, et facile avec Step Functions.

| Démo | Histoire | Modèle | Durée |
|---|---|---|---|
| [01-human-approval](01-human-approval/README.fr.md) | Une dépense de plus de 100 EUR attend qu'un manager clique sur un lien dans un e-mail | Pause en attendant un humain (callback) | 10 min |
| [02-saga](02-saga/README.fr.md) | Un voyage demande un vol, un hôtel et une voiture. Si l'un échoue, on annule les autres | Saga avec compensation | 10 min |
| [03-retry-backoff](03-retry-backoff/README.fr.md) | L'API de taux de change d'un partenaire échoue de temps en temps | Retry, backoff, jitter, solution de repli | 10 min |

Les state machines utilisent **JSONata** et les **variables** (`Assign`), la façon moderne de les écrire (pas JSONPath).

**État :** testé sur un PC avec l'AWS Emulator (Docker), pas encore sur AWS. **Répétez sur AWS avant le cours.** Voir [Ce qui a été testé](#ce-qui-a-été-testé).

## Avant le cours

Il vous faut l'**AWS CLI** et la **SAM CLI**. Python n'est pas nécessaire sur votre PC : les fonctions utilisent seulement le SDK AWS, que Lambda fournit déjà.

Dans PowerShell :

```powershell
cd C:\temp\aws-demos\quick-demo-stepfunctions\scripts
aws sts get-caller-identity                       # le bon compte ?
.\deploy.ps1 -Demo all -Email vous@exemple.com    # environ 3 minutes par démo
```

**Git Bash, Linux ou CloudShell :** lancez `bash deploy.sh --demo all --email vous@exemple.com` dans le même dossier.

- **Démo d'approbation :** vous recevez un e-mail *AWS Notification - Subscription Confirmation*. Cliquez sur **Confirm subscription**, sinon aucun e-mail d'approbation n'arrivera.
- **Une autre région :** ajoutez `-Region eu-west-3` (ou `--region eu-west-3`) à **chaque** script. Par défaut : eu-central-1.
- **Un profil AWS :** ajoutez `-AwsProfile mon-profil` (ou `--profile mon-profil`).
- **PowerShell refuse les scripts :** lancez d'abord `Set-ExecutionPolicy -Scope Process Bypass`.
- **Une seule démo :** utilisez `-Demo approval`, `saga` ou `retry`. Seule la démo d'approbation demande `-Email`.

## Scripts

| Script | Ce qu'il fait |
|---|---|
| `deploy.ps1` / `deploy.sh` | Déploie une démo, ou les trois, avec SAM. Relancez-le après une modification |
| `start.ps1` / `start.sh` | Lance une exécution avec un fichier d'entrée, attend la fin, puis affiche le résultat et un lien vers la console |
| `cleanup.ps1` / `cleanup.sh` | Supprime une démo, ou les trois, et leurs logs Lambda |

Exemple : `.\start.ps1 -Demo saga -Event car-failure`. Sans `-Event`, le script liste les fichiers d'entrée.

Les stacks s'appellent `sfn-demo-approval`, `sfn-demo-saga` et `sfn-demo-retry`.

## Coût et nettoyage

Quelques centimes au plus. Step Functions offre 4 000 transitions d'état gratuites par mois, et chaque démo en utilise quelques dizaines.

```powershell
.\cleanup.ps1 -Demo all
```

Le nettoyage garde exprès la stack `aws-sam-cli-managed-default` : SAM y range ses fichiers, et d'autres projets peuvent s'en servir.

## Ce qui a été testé

Sur un PC, avec l'[AWS Emulator](https://docs.aws.amazon.com/emulator/) dans Docker :

- les trois démos, déployées avec `deploy.ps1` et `deploy.sh` ;
- chaque fichier d'entrée, avec `start.ps1` et `start.sh` : les résultats sont ceux des README ;
- la page d'approbation : confirmer, refuser, réutiliser un lien (« Link expired »), lien cassé ;
- `cleanup.ps1` et `cleanup.sh` : il ne reste ni stack ni log group.

**À vérifier pendant la répétition sur AWS.** L'émulateur ne peut pas montrer :

- l'e-mail (SNS) et le lien qui passe par API Gateway : le test a appelé directement la fonction d'approbation ;
- les vrais délais entre les retries ;
- le délai de 15 minutes de la démo d'approbation.

L'émulateur ne sait pas lire la définition d'une state machine dans un fichier envoyé par SAM. Pour le test seulement, les définitions ont été copiées dans les templates. Les fichiers d'ici n'ont pas changé.
