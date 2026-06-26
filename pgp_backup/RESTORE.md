<div align="right">
  <a href="#fr">🇫🇷 Français</a> • <a href="#en">🇬🇧 English</a>
</div>
<a id="fr"></a>

# Restauration d'un backup

Pré-requis : la **clé privée GPG** (hors-ligne) + sa passphrase, `docker`, `gpg`, `tar`.

## 1. Récupérer + déchiffrer

```bash
git clone -b monero git@github.com:ShjnAki/backup_apps_vps.git
cd backup_apps_vps
gpg --decrypt monero-backup-AAAA-MM-JJ.tar.gpg > bundle.tar
mkdir restore && tar xf bundle.tar -C restore && cd restore
sha256sum -c manifest.sha256        # doit afficher "OK" pour chaque fichier
```

## 2. Restaurer la BDD (conteneur db en marche)

```bash
# ATTENTION : écrase les données actuelles de la base cible.
docker exec -i monero_dashboard-db-1 \
  pg_restore -U monero_dashboard -d monero_dashboard_production --clean --if-exists \
  < db.dump
```

## 3. Restaurer les fichiers (volume ActiveStorage)

```bash
docker run --rm -v monero_dashboard_moonlight_storage:/data -v "$PWD:/in" alpine \
  sh -c "cd /data && tar xzf /in/storage.tar.gz"
```

## 4. Redémarrer + vérifier

```bash
docker compose restart web
curl -sI https://guns.lol/shin_aki | head -1
```

<div align="right"><a href="#fr">⬆️ Retour en haut</a></div>

---

<a id="en"></a>

# Restoring a backup

Requirements: the **GPG private key** (kept offline) + its passphrase, `docker`, `gpg`, `tar`.

## 1. Fetch + decrypt

```bash
git clone -b monero git@github.com:ShjnAki/backup_apps_vps.git
cd backup_apps_vps
gpg --decrypt monero-backup-YYYY-MM-DD.tar.gpg > bundle.tar
mkdir restore && tar xf bundle.tar -C restore && cd restore
sha256sum -c manifest.sha256        # must print "OK" for every file
```

## 2. Restore the database (db container running)

```bash
# WARNING: this overwrites the current data of the target database.
docker exec -i monero_dashboard-db-1 \
  pg_restore -U monero_dashboard -d monero_dashboard_production --clean --if-exists \
  < db.dump
```

## 3. Restore the files (ActiveStorage volume)

```bash
docker run --rm -v monero_dashboard_monero_storage:/data -v "$PWD:/in" alpine \
  sh -c "cd /data && tar xzf /in/storage.tar.gz"
```

## 4. Restart + verify

```bash
docker compose restart web
curl -sI https://www.getmonero.org/ | head -1
```

<div align="right"><a href="#fr">⬆️ Back to Top</a></div>
