#!/usr/bin/env bash
# Week 6: copy the database from the hand-built EC2 server into RDS.
#
# Run it ON the EC2 server (it can reach both databases once you allow the
# server's security group into the RDS security group for port 5432).
#
#   RDS_HOST=link-shortener-dev.xxxx.eu-west-2.rds.amazonaws.com \
#   RDS_SECRET_ARN=arn:aws:secretsmanager:... \
#   ./migrate-db.sh
set -euo pipefail

: "${RDS_HOST:?}" "${RDS_SECRET_ARN:?}"
SRC_DB="${SRC_DB:-links}"
SRC_USER="${SRC_USER:-links}"
DUMP=/tmp/links.dump

echo "1/4 dumping the old database"
pg_dump -h 127.0.0.1 -U "$SRC_USER" -d "$SRC_DB" -Fc -f "$DUMP"

echo "2/4 reading the RDS password from Secrets Manager"
SECRET=$(aws secretsmanager get-secret-value --secret-id "$RDS_SECRET_ARN" --query SecretString --output text)
export PGPASSWORD=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["password"])' "$SECRET")
RDS_USER=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["username"])' "$SECRET")

echo "3/4 restoring into RDS"
pg_restore -h "$RDS_HOST" -U "$RDS_USER" -d links --no-owner --clean --if-exists "$DUMP"

echo "4/4 comparing row counts"
OLD=$(PGPASSWORD="" psql -h 127.0.0.1 -U "$SRC_USER" -d "$SRC_DB" -tAc "select count(*) from links")
NEW=$(psql -h "$RDS_HOST" -U "$RDS_USER" -d links -tAc "select count(*) from links")
echo "old: $OLD  new: $NEW"
[ "$OLD" = "$NEW" ] && echo "row counts match" || { echo "ROW COUNTS DIFFER"; exit 1; }
