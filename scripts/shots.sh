#!/usr/bin/env bash
# Draws the README's screenshots into docs/art, from made-up data in the local test Postgres.
# usage: scripts/shots.sh
set -euo pipefail
unset PGPASSWORD
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CC_WRAPPER="$ROOT/.local/linux-render/root/usr/bin/wgpu-clang"
[ -x "$CC_WRAPPER" ] || "$ROOT/scripts/setup-linux-render.sh" >&2
export PATH="$HOME/.blood/bin:$PATH"
SERVER="postgres://postgres:testpw@127.0.0.1:54329"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"; psql "$SERVER/postgres" -qc "drop database if exists bloodbank with (force)" || true' EXIT

psql "$SERVER/postgres" -qc "drop database if exists bloodbank with (force)" 2>/dev/null
psql "$SERVER/postgres" -qc "create database bloodbank"
psql "$SERVER/bloodbank" -q -v ON_ERROR_STOP=1 -f "$ROOT/scripts/demo-seed.sql"

(cd "$ROOT/pkg/dbx" && BLOOD_CC="$CC_WRAPPER" blood build dbx.main --release -o "$tmp/app") >&2
shot() {
  local out="$ROOT/docs/art/$1.png"; shift
  mkdir -p "$tmp/home"
  env VEIN_HOME="$tmp/home" VEIN_URL="$SERVER/bloodbank?sslmode=disable" VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json "$@" \
    timeout 120 "$tmp/app" --headless-render "$out" --frames 2 >&2
  rm -rf "$tmp/home"
  echo "$out"
}
shot table VEIN_TABLE=clinic.donor VEIN_SHOW=pending VEIN_EDIT="Vlad Tepes"
shot query VEIN_TABLE=clinic.donor VEIN_SQL="-- Who keeps the fridge full?
select d.blood_type, count(*) as donations,
  round(sum(n.volume_ml) / 1000.0, 1) as litres
from clinic.donation n
join clinic.donor d on d.id = n.donor_id
where n.status <> 'discarded'
group by d.blood_type
order by litres desc;" VEIN_TYPE="

select * from clinic.do"
shot review VEIN_TABLE=clinic.donor VEIN_SHOW=review VEIN_EDIT="Vlad Tepes"
