#!/usr/bin/env python3
"""Save a copy of the live database on this Mac, then prove it can be restored.

Run: python3 scripts/back-up-database.py
Check a saved copy again: python3 scripts/back-up-database.py "<file>.dump"

Asks for the database password and only reads from Supabase. The copy holds people's details,
so it goes in a private folder outside the repo. Needs PostgreSQL 17's command line tools.
"""
import datetime
import getpass
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

FOLDER = Path.home() / "BrickValue backups"
SCHEMAS = ["public", "better_auth", "supabase_migrations"]
# Saved prices: most of the database, and the app fetches them again when they are missing.
PRICES = ["public.api_cache", "public.market_snapshots"]
LIVE = {"PGHOST": "aws-1-ap-southeast-1.pooler.supabase.com", "PGPORT": "5432", "PGDATABASE": "postgres",
        "PGUSER": "postgres.nzgwcdqyvxdefwukumsm", "PGSSLMODE": "verify-full", "PGREQUIREAUTH": "scram-sha-256"}
# Supabase signs its own certificate. The server already keeps it, so read it from there.
SUPABASE_ROOT = Path(__file__).resolve().parents[1] / "src/lib/auth.ts"
# PG settings left in the shell must not redirect or weaken the connection.
SHELL = {name: value for name, value in os.environ.items() if not name.startswith("PG")}
PSQL = ["psql", "-XqAtw", "-v", "ON_ERROR_STOP=1"]
# The same value must read as the same text in both databases.
SAME_TEXT = "set timezone='UTC'; set datestyle='ISO, MDY'; set intervalstyle='postgres'; set extra_float_digits=1; set bytea_output='hex';"


def run(args, env, query=None):
    result = subprocess.run(args, env=env, input=query, text=True, capture_output=True)
    if result.returncode:
        # Only the error and the server's reason: other lines can quote people's details.
        errors = [line for line in result.stderr.splitlines() if re.search(r"error:|fatal:|error message from server:", line, re.I)]
        raise RuntimeError(" ".join(errors[:2]) or f"{args[0]} stopped")
    return result.stdout


def fingerprints(ask):
    """Row count and a sum over every row's contents, for each table."""
    names = ask("select format('%I.%I', schemaname, tablename) from pg_tables "
                f"where schemaname in ({', '.join(repr(s) for s in SCHEMAS)}) order by 1;").split("\n")
    union = " union all ".join(
        f"select '{name}', count(*), coalesce(sum(('x' || left(md5(whole_row::text), 15))::bit(60)::bigint), 0) from {name} whole_row"
        for name in names if name and name not in PRICES)
    return {line.split("|")[0]: line.split("|", 1)[1] for line in ask(union + ";").split("\n") if line}


def save(copy, password):
    certificate = re.search(r"-----BEGIN CERTIFICATE-----.+?-----END CERTIFICATE-----", SUPABASE_ROOT.read_text(), re.S)[0]
    with tempfile.NamedTemporaryFile("w", suffix=".crt") as root:
        root.write(certificate)
        root.flush()
        copy_from_live(copy, {**SHELL, **LIVE, "PGSSLROOTCERT": root.name, "PGPASSWORD": password, "PGCLIENTENCODING": "UTF8"})


def copy_from_live(copy, env):
    with subprocess.Popen(PSQL, env=env, text=True, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as live:
        def ask(query):
            try:
                live.stdin.write(query + "\n\\echo --done--\n")
                live.stdin.flush()
            except BrokenPipeError:
                pass
            lines = []
            for line in live.stdout:
                if line == "--done--\n":
                    return "".join(lines).strip()
                lines.append(line)
            raise RuntimeError(live.stderr.read().strip().split("\n")[0])

        # One snapshot, so the copy and the counts describe the same moment while the app keeps running.
        snapshot = ask(f"{SAME_TEXT} set statement_timeout=0; begin isolation level repeatable read read only; select pg_export_snapshot();")
        print("Connected. Copying...", flush=True)
        run(["pg_dump", "--no-password", "--format=custom", f"--snapshot={snapshot}", f"--file={copy}", *(f"--schema={s}" for s in SCHEMAS),
             *(f"--exclude-table-data={table}" for table in PRICES)], env)
        expected = fingerprints(ask)
        live.stdin.close()
    copy.with_suffix(".json").write_text(json.dumps(expected, indent=1))


def check(copy):
    """Restore the copy into a throwaway database on this Mac and compare every table."""
    expected = json.loads(copy.with_suffix(".json").read_text())
    with tempfile.TemporaryDirectory(prefix="bv-check-") as folder:
        env = {**SHELL, "LC_ALL": "C", "PGCLIENTENCODING": "UTF8",
               "PGHOST": folder, "PGPORT": "55440", "PGUSER": "postgres", "PGDATABASE": "postgres"}
        run(["initdb", "-D", f"{folder}/data", "-U", "postgres", "-A", "trust", "-E", "UTF8", "--no-locale"], env)
        server = ["pg_ctl", "-D", f"{folder}/data", "-l", f"{folder}/log", "-w"]
        run([*server, "-o", f"-k {folder} -h '' -p 55440", "start"], env)
        try:
            run(PSQL, env, "drop schema public; create schema extensions; create extension pgcrypto schema extensions; "
                'create extension "uuid-ossp" schema extensions; create role anon; create role authenticated; '
                "create role service_role; create role brickvalue_sign_in;")
            run(["pg_restore", "--exit-on-error", "--no-owner", "--no-privileges", "--dbname=postgres", str(copy)], env)
            restored = fingerprints(lambda query: run(PSQL, env, SAME_TEXT + query).strip())
        finally:
            run([*server, "-m", "immediate", "stop"], env)
    different = sorted(name for name in expected.keys() | restored.keys() if expected.get(name) != restored.get(name))
    if different:
        sys.exit(f"Checked: these tables differ from the live database: {', '.join(different)}. Don't rely on this copy.")
    rows = sum(int(value.split("|")[0]) for value in expected.values())
    print(f"Checked: restored it on this Mac. All {len(expected)} tables and {rows:,} rows match the live database.")
    print("Left out: saved LEGO prices, which the app fetches again by itself.")


os.umask(0o077)
if len(sys.argv) > 1:
    saved = Path(sys.argv[1])
else:
    FOLDER.mkdir(exist_ok=True)
    saved = FOLDER / f"brickvalue {datetime.datetime.now():%Y-%m-%d %H.%M.%S}.dump"
    password = getpass.getpass("Database password (nothing shows while you type): ")
    for attempt in range(1, 4):
        try:
            save(saved, password)
            break
        except RuntimeError as error:
            saved.unlink(missing_ok=True)
            reason = str(error).lower()
            if "certificate" in reason or "requirement" in reason:
                sys.exit("Could not prove that this is Supabase, so your password was not sent. Nothing was saved.")
            if "password" in reason:
                sys.exit(f"Supabase refused that password. Nothing was saved.\nIts words: {error}")
            if attempt == 3:
                sys.exit(f"Nothing was saved after three tries. {error}")
            print(f"The copy stopped partway. Trying again ({attempt + 1} of 3)...", flush=True)
    print(f"Saved: {saved} ({saved.stat().st_size / 1e6:.1f} MB)", flush=True)
try:
    check(saved)
except RuntimeError as error:
    sys.exit(f"The copy is saved, but checking it failed: {error}")
