<div align="right">
  <a href="#fr">🇫🇷 Français</a> • <a href="#en">🇬🇧 English</a>
</div>
<a id="fr"></a>

# 🔐 backup_apps_vps

Sauvegarde **chiffrée** et **automatisée** des applications hébergées sur mon VPS (base de données PostgreSQL + fichiers ActiveStorage), poussée dans ce dépôt Git privé sous forme d'archives `.gpg`.

> Chaque sauvegarde est chiffrée **avant** de quitter le serveur : le dépôt ne contient que des fichiers illisibles sans la clé privée GPG.

## 🧩 Ce que fait le script

Le script `backup.sh` exécute, à chaque lancement :

1. **Dump de la base** PostgreSQL au format custom compressé (`pg_dump -Fc`), depuis le conteneur Docker.
2. **Archivage des fichiers** du volume ActiveStorage (monté en lecture seule).
3. **Manifest + sommes de contrôle** SHA-256 pour vérifier l'intégrité à la restauration.
4. **Chiffrement** de l'ensemble en une seule archive `.tar.gpg` vers une clé publique GPG.
5. **Élagage (rétention)** : conserve les `KEEP_DAILY` dernières sauvegardes quotidiennes + la plus récente de chacune des `KEEP_WEEKLY` dernières semaines ISO.
6. **Commit en historique plat** (`--orphan`) puis _force-push_ : le dépôt ne garde jamais d'historique, donc sa taille reste minimale.
7. **Ping de monitoring** : signale le succès (ou l'échec) à une URL [Healthchecks](https://healthchecks.io/).

## ⚙️ Configuration

Le script lit toute sa configuration depuis un fichier `.env` (jamais commité). Voir [`.env.example`](.env.example) :

| Variable                     | Description                                       |
| :--------------------------- | :------------------------------------------------ |
| `DB_CONTAINER`               | Nom du conteneur Docker de la base                |
| `DB_USER` / `DB_NAME`        | Utilisateur et nom de la base                     |
| `STORAGE_VOLUME`             | Nom du volume Docker des fichiers                 |
| `GPG_RECIPIENT`              | Identifiant de la clé **publique** de chiffrement |
| `REPO_DIR`                   | Dossier local du dépôt de sauvegardes             |
| `BRANCH`                     | Branche cible (une par application)               |
| `KEEP_DAILY` / `KEEP_WEEKLY` | Politique de rétention                            |
| `HC_URL`                     | URL de monitoring Healthchecks                    |

## 🚀 Installation

```bash
# 1. Importer la clé PUBLIQUE de chiffrement sur le serveur
gpg --import public-key.asc

# 2. Créer la config à partir de l'exemple
cp .env.example /opt/backups/backup-moonlight.env
nano /opt/backups/backup-moonlight.env

# 3. Tester
./backup-moonlight.sh /opt/backups/backup-moonlight.env
```

## ⏰ Automatisation (cron)

Sauvegarde quotidienne à 3 h du matin :

```cron
0 3 * * * /opt/backups/backup-moonlight.sh /opt/backups/backup-moonlight.env >> /var/log/backup.log 2>&1
```

## ♻️ Restauration

La procédure complète est dans **[RESTORE.md](RESTORE.md)**.
La **clé privée GPG** (conservée hors-ligne) et sa passphrase sont indispensables pour déchiffrer.

<br>

<div align="right"><a href="#fr">⬆️ Retour en haut</a></div>

---

<a id="en"></a>

# 🔐 backup_apps_vps

**Encrypted** and **automated** backups of the apps hosted on my VPS (PostgreSQL database + ActiveStorage files), pushed to this private Git repo as `.gpg` archives.

> Every backup is encrypted **before** it leaves the server: the repo only ever holds files that are unreadable without the GPG private key.

## 🧩 What the script does

On each run, `backup-moonlight.sh`:

1. **Dumps the database** in PostgreSQL's compressed custom format (`pg_dump -Fc`), straight from the Docker container.
2. **Archives the files** from the ActiveStorage volume (mounted read-only).
3. **Manifest + SHA-256 checksums** to verify integrity at restore time.
4. **Encrypts** everything into a single `.tar.gpg` archive to a GPG public key.
5. **Pruning (retention)**: keeps the last `KEEP_DAILY` daily backups + the most recent of each of the last `KEEP_WEEKLY` ISO weeks.
6. **Flat-history commit** (`--orphan`) then _force-push_: the repo never keeps history, so its size stays minimal.
7. **Monitoring ping**: reports success (or failure) to a [Healthchecks](https://healthchecks.io/) URL.

## ⚙️ Configuration

The script reads all of its configuration from a `.env` file (never committed). See [`.env.example`](.env.example):

| Variable                     | Description                                 |
| :--------------------------- | :------------------------------------------ |
| `DB_CONTAINER`               | Database Docker container name              |
| `DB_USER` / `DB_NAME`        | Database user and name                      |
| `STORAGE_VOLUME`             | Docker volume name for the files            |
| `GPG_RECIPIENT`              | Identifier of the **public** encryption key |
| `REPO_DIR`                   | Local folder of the backup repo             |
| `BRANCH`                     | Target branch (one per app)                 |
| `KEEP_DAILY` / `KEEP_WEEKLY` | Retention policy                            |
| `HC_URL`                     | Healthchecks monitoring URL                 |

## 🚀 Setup

```bash
# 1. Import the PUBLIC encryption key on the server
gpg --import public-key.asc

# 2. Create the config from the example
cp .env.example /opt/backups/backup-moonlight.env
nano /opt/backups/backup-moonlight.env

# 3. Test it
./backup-moonlight.sh /opt/backups/backup-moonlight.env
```

## ⏰ Automation (cron)

Daily backup at 3 a.m.:

```cron
0 3 * * * /opt/backups/backup-moonlight.sh /opt/backups/backup-moonlight.env >> /var/log/backup.log 2>&1
```

## ♻️ Restore

The full procedure lives in **[RESTORE.md](RESTORE.md)**.
The **GPG private key** (kept offline) and its passphrase are required to decrypt.

<br>
# Restoring a backup

Requirements: the **GPG private key** (kept offline) + its passphrase, `docker`, `gpg`, `tar`.

## 1. Fetch + decrypt

```bash
git clone -b moonlight git@github.com:ShjnAki/backup_apps_vps.git
cd backup_apps_vps
gpg --decrypt moonlight-backup-YYYY-MM-DD.tar.gpg > bundle.tar
mkdir restore && tar xf bundle.tar -C restore && cd restore
sha256sum -c manifest.sha256        # must print "OK" for every file
```

## 2. Restore the database (db container running)

```bash
# WARNING: this overwrites the current data of the target database.
docker exec -i moonlight_dashboard-db-1 \
  pg_restore -U moonlight_dashboard -d moonlight_dashboard_production --clean --if-exists \
  < db.dump
```

## 3. Restore the files (ActiveStorage volume)

```bash
docker run --rm -v moonlight_dashboard_moonlight_storage:/data -v "$PWD:/in" alpine \
  sh -c "cd /data && tar xzf /in/storage.tar.gz"
```

## 4. Restart + verify

```bash
docker compose restart web
curl -sI https://guns.lol/shin_aki | head -1
```

<div align="right"><a href="#en">⬆️ Back to top</a></div>
