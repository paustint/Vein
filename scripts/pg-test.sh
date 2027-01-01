#!/usr/bin/env bash
# Disposable local Postgres for tests. No sudo, no Docker: binaries are unpacked from
# Ubuntu .debs into .local/ (or taken from PG_BIN, e.g. a Homebrew install on macOS).
# usage: scripts/pg-test.sh start|stop|status|seed-big|psql [args]
#        scripts/pg-test.sh start-tls|stop-tls   a second server that only speaks TLS
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOCAL="$ROOT/.local"; DATA="$LOCAL/pgdata"; PORT="${PGTEST_PORT:-54329}"
mkdir -p "$LOCAL"
if [ -z "${PG_BIN:-}" ]; then
  PG_BIN="$LOCAL/pgroot/usr/lib/postgresql/16/bin"
  if [ ! -x "$PG_BIN/initdb" ]; then
    mkdir -p "$LOCAL/pgdl"
    (cd "$LOCAL/pgdl" && apt-get download postgresql-16 postgresql-client-16 >/dev/null
     for f in *.deb; do dpkg -x "$f" "$LOCAL/pgroot"; done)
  fi
fi
TLS_DATA="$LOCAL/pgdata-tls"; TLS="$LOCAL/tls"; TLS_PORT="${PGTEST_TLS_PORT:-54330}"
# A CA of our own, a server certificate that names `localhost` only (so that
# verify-full against 127.0.0.1 has something to refuse), and a second CA that
# signed nothing.
certs() {
  [ -f "$TLS/done" ] && return 0
  rm -rf "$TLS"; mkdir -p "$TLS"
  # A config of our own: with the system's, OpenSSL 1.1 and -addext name an extension twice.
  printf '%s\n' '[req]' 'distinguished_name=dn' 'x509_extensions=ca' '[dn]' '[ca]' 'basicConstraints=critical,CA:TRUE' \
    'keyUsage=critical,keyCertSign,cRLSign' 'subjectKeyIdentifier=hash' > "$TLS/ca.cnf"
  for ca in ca other-ca; do
    openssl req -x509 -config "$TLS/ca.cnf" -newkey rsa:2048 -nodes -days 3650 -subj "/CN=dbx test $ca" \
      -keyout "$TLS/$ca.key" -out "$TLS/$ca.crt" 2>/dev/null
  done
  openssl req -newkey rsa:2048 -nodes -subj "/CN=localhost" -keyout "$TLS/server.key" -out "$TLS/server.csr" 2>/dev/null
  printf 'subjectAltName=DNS:localhost\nextendedKeyUsage=serverAuth\n' > "$TLS/server.ext"
  openssl x509 -req -in "$TLS/server.csr" -CA "$TLS/ca.crt" -CAkey "$TLS/ca.key" -CAcreateserial \
    -days 3650 -extfile "$TLS/server.ext" -out "$TLS/server.crt" 2>/dev/null
  chmod 600 "$TLS"/*.key
  touch "$TLS/done"
}
export PGPASSWORD=testpw
q() { "$PG_BIN/psql" -X -v ON_ERROR_STOP=1 -h 127.0.0.1 -p "$PORT" -U postgres "$@"; }
case "${1:-start}" in
  start)
    if [ ! -f "$DATA/PG_VERSION" ]; then
      echo testpw > "$LOCAL/pwfile"
      "$PG_BIN/initdb" -D "$DATA" -U postgres --pwfile="$LOCAL/pwfile" --auth=scram-sha-256 --encoding=UTF8 >/dev/null
    fi
    "$PG_BIN/pg_ctl" -D "$DATA" status >/dev/null 2>&1 || \
      "$PG_BIN/pg_ctl" -D "$DATA" -l "$LOCAL/pg.log" -w \
        -o "-p $PORT -k /tmp -c listen_addresses=127.0.0.1 -c max_locks_per_transaction=512 -c max_connections=300 -c fsync=off" start >/dev/null
    echo "postgres ready: postgres://postgres:testpw@127.0.0.1:$PORT/postgres" ;;
  start-tls)
    certs
    if [ ! -f "$TLS_DATA/PG_VERSION" ]; then
      echo testpw > "$LOCAL/pwfile"
      "$PG_BIN/initdb" -D "$TLS_DATA" -U postgres --pwfile="$LOCAL/pwfile" --auth=scram-sha-256 --encoding=UTF8 >/dev/null
    fi
    printf 'hostssl all all 127.0.0.1/32 scram-sha-256\nhostssl all all ::1/128 scram-sha-256\n' > "$TLS_DATA/pg_hba.conf"
    "$PG_BIN/pg_ctl" -D "$TLS_DATA" status >/dev/null 2>&1 || \
      "$PG_BIN/pg_ctl" -D "$TLS_DATA" -l "$LOCAL/pg-tls.log" -w \
        -o "-p $TLS_PORT -k /tmp -c listen_addresses=127.0.0.1 -c ssl=on -c ssl_cert_file='$TLS/server.crt' -c ssl_key_file='$TLS/server.key'" start >/dev/null
    echo "postgres (TLS only) ready on 127.0.0.1:$TLS_PORT, CA $TLS/ca.crt" ;;
  stop-tls) "$PG_BIN/pg_ctl" -D "$TLS_DATA" -m fast stop ;;
  stop) "$PG_BIN/pg_ctl" -D "$DATA" -m fast stop ;;
  status) "$PG_BIN/pg_ctl" -D "$DATA" status ;;
  psql) shift; q "$@" ;;
  seed-big)
    q -d postgres -qc "drop database if exists bigcat" -qc "create database bigcat"
    q -d bigcat -q <<'SQL'
do $$ begin
  for s in 1..300 loop
    execute format('create schema tenant_%s', lpad(s::text,3,'0'));
    for t in 1..20 loop
      execute format('create table tenant_%s.t%s (id bigserial primary key, name text, amount numeric(12,2), meta jsonb, created_at timestamptz default now())', lpad(s::text,3,'0'), lpad(t::text,2,'0'));
    end loop;
    commit;
  end loop;
end $$;
insert into tenant_001.t01(name, amount, meta) select 'row '||g, g*1.5, jsonb_build_object('n',g) from generate_series(1,100000) g;
analyze tenant_001.t01;
SQL
    echo "seeded bigcat: 300 schemas, 6000 tables" ;;
  *) echo "usage: $0 start|stop|status|seed-big|psql|start-tls|stop-tls" >&2; exit 2 ;;
esac
