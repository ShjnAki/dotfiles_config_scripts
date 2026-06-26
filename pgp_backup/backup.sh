#!/usr/bin/env bash

# Daily encrypted backup of my app (database + files).
set -euo pipefail

CONFIG="${1:-/opt/backups/backup-moonlight.env}"
# shellcheck disable=SC1090
source "$CONFIG"

DATE="$(date +%F)"
WORK="$(mktemp -d)"
HAD_ERROR=1
cleanup() {
  rm -rf "$WORK"
  if [ "$HAD_ERROR" -ne 0 ]; then
    curl -fsS --max-time 10 "${HC_URL}/fail" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

# 1. Database dump (compressed custom format)
docker exec "$DB_CONTAINER" pg_dump -Fc -U "$DB_USER" "$DB_NAME" > "$WORK/db.dump"

# 2. Archive the files volume (read-only)
docker run --rm -v "${STORAGE_VOLUME}:/data:ro" -v "$WORK:/out" alpine \
  tar czf /out/storage.tar.gz -C /data .

# 3. Manifest + checksums
( cd "$WORK" && sha256sum db.dump storage.tar.gz > manifest.sha256 )
printf 'app: moonlight\ndate: %s\ndb: %s\n' "$DATE" "$DB_NAME" > "$WORK/manifest.txt"

# 4. Bundle + encryption (single gpg to the public key)
tar cf "$WORK/bundle.tar" -C "$WORK" db.dump storage.tar.gz manifest.sha256 manifest.txt
gpg --batch --yes --trust-model always --encrypt --recipient "$GPG_RECIPIENT" \
    --output "$REPO_DIR/moonlight-backup-$DATE.tar.gpg" "$WORK/bundle.tar"

# 5. Pruning: KEEP_DAILY daily backups + the most recent of the last KEEP_WEEKLY ISO weeks
cd "$REPO_DIR"
mapfile -t files < <(ls -1 moonlight-backup-*.tar.gpg 2>/dev/null | sort -r)
declare -A keep
for f in "${files[@]:0:KEEP_DAILY}"; do keep["$f"]=1; done
declare -A week_seen; weekcount=0
for f in "${files[@]}"; do
  d="${f#moonlight-backup-}"; d="${d%.tar.gpg}"
  wk="$(date -d "$d" +%G-%V)"
  if [ -z "${week_seen[$wk]:-}" ]; then
    week_seen[$wk]=1
    if [ "$weekcount" -lt "$KEEP_WEEKLY" ]; then keep["$f"]=1; weekcount=$((weekcount+1)); fi
  fi
done
for f in "${files[@]}"; do [ -z "${keep[$f]:-}" ] && rm -f "$f"; done

# 6. Commit as flat history on the app branch + force-push
git branch -D __flat 2>/dev/null || true
git add -A
git checkout -q --orphan __flat
git commit -q -m "moonlight backup $DATE"
git branch -q -M __flat "$BRANCH"
git push -f origin "$BRANCH"

# 7. Success
HAD_ERROR=0
curl -fsS --max-time 10 "$HC_URL" >/dev/null 2>&1 || true
echo "Backup $DATE OK"