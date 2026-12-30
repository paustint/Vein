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
psql "$SERVER/bloodbank" -q -v ON_ERROR_STOP=1 <<'SQL'
select setseed(0.42);
create schema clinic; create schema lab; create schema logistics; create schema research; create schema staff; create schema billing;
create type clinic.blood_type as enum ('O+','O-','A+','A-','B+','B-','AB+','AB-');
create table clinic.donor(id bigint primary key generated always as identity, name text not null, blood_type clinic.blood_type not null, city text, born date not null, visits int not null default 0, nickname text, joined timestamptz not null default now());
create table clinic.donation(id bigint primary key generated always as identity, donor_id bigint not null references clinic.donor, drawn_at timestamptz not null, volume_ml int not null check (volume_ml > 0), hemoglobin numeric(4,1) not null, status text not null, notes text);
create table clinic.appointment(id bigint primary key generated always as identity, donor_id bigint references clinic.donor, at timestamptz);
create view clinic.regulars as select * from clinic.donor where visits > 8;
create table lab.sample(id bigint primary key, donation_id bigint, tested_at timestamptz);
create table logistics.fridge(id int primary key, label text, celsius numeric(3,1));
insert into clinic.donor(name, blood_type, city, born, visits, nickname, joined)
select (array['Mina','Lucy','Arthur','Quincey','Carmilla','Orlok','Selene','Blade','Akasha','Lestat','Viktor','Marceline','Alucard','Edward','Claudia','Louis'])[1 + (n * 7) % 16] || ' ' || (array['Harker','Westenra','Holmwood','Morris','Karnstein','Graf','Corvin','Brooks','Seward','Lioncourt','Tepes','Abadeer'])[1 + (n * 5) % 12],
  (enum_range(null::clinic.blood_type))[1 + floor(random() * random() * 8)::int], (array['Whitby','Sighisoara','Wismar','Forks','New Orleans','Prague','Exeter'])[1 + (n * 3) % 7],
  date '1960-01-01' + (random() * 15000)::int, (random() * 14)::int, case when n % 4 = 0 then (array['The Count','Night shift','Red','Bat'])[1 + (n / 4) % 4] end, timestamptz '2024-02-01 09:00+00' + n * interval '7 hours 13 minutes'
from generate_series(1, 640) n;
insert into clinic.donation(donor_id, drawn_at, volume_ml, hemoglobin, status, notes)
select 1 + (random() * 639)::int, timestamptz '2026-01-02 08:30+00' + n * interval '3 hours 17 minutes', (array[450,450,450,470,350])[1 + n % 5], round((12.5 + random() * 4)::numeric, 1), (array['stored','stored','tested','shipped','discarded'])[1 + (n * 3) % 5], case when n % 6 = 0 then 'Asked for a biscuit' when n % 11 = 0 then 'Fainted, politely' end
from generate_series(1, 2400) n;
analyze;
SQL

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
