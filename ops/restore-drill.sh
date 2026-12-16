#!/usr/bin/env bash
# Restore test: add books, back up, drop the table, restore, show the data again.
#   ops/ssm-run.sh db 'file:ops/restore-drill.sh'
set -euo pipefail

sql() { runuser -u postgres -- psql -d campus -v ON_ERROR_STOP=1 -c "$1"; }

sql "INSERT INTO items (title, author) SELECT t, a FROM (VALUES
  ('Abai Zholy', 'Mukhtar Auezov'), ('Koshpendiler', 'Ilyas Yessenberlin')) AS v(t, a)
  WHERE NOT EXISTS (SELECT 1 FROM items WHERE items.title = v.t)"
echo "=== before"
sql "SELECT id, title, author FROM items ORDER BY id"
/opt/ops/backup.sh
echo "=== drop the table"
sql "DROP TABLE items"
sql "SELECT to_regclass('public.items') AS items_table"
echo "=== restore"
/opt/ops/restore.sh postgres latest
sql "SELECT id, title, author FROM items ORDER BY id"
