"""Run a migration against staging before it ever touches production.

Local development is MariaDB and non-strict; production is MySQL 8 in strict
mode. A migration that works locally can still fail on production over a missing
default, a zero date, or a value that does not fit - and that failure has taken
the live site down before.

laquete_staging is a schema-identical, data-free copy on the production host, so
it has production's engine, version and sql_mode. Anything that breaks there
would have broken production.

    python _stage_check.py migrations/020_something.sql
"""
import sys

import paramiko

import _secrets

STAGING = "laquete_staging"


def main():
    if len(sys.argv) < 2:
        sys.exit("usage: python _stage_check.py <migration.sql>")

    path = sys.argv[1]
    with open(path, encoding="utf-8") as handle:
        migration = handle.read()

    ssh = paramiko.SSHClient()
    ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    ssh.connect(_secrets.HOST, username=_secrets.SSH_USER,
                password=_secrets.ssh_password(), timeout=120)

    def run(command):
        _, out, err = ssh.exec_command(command)
        text = out.read().decode(errors="ignore")
        out.channel.recv_exit_status()
        return (text + err.read().decode(errors="ignore")).strip()

    db = _secrets.db_password()

    # Rebuild staging from the current live schema first, so the migration is
    # tested against what production actually looks like today rather than
    # whatever the last run left behind.
    print("rebuilding staging from the live schema ...")
    run("mysql -uphpuser -p%s -e 'drop database if exists %s; "
        "create database %s character set utf8mb4;' 2>/dev/null"
        % (db, STAGING, STAGING))
    run("mysqldump -uphpuser -p%s --no-data --routines --triggers laquete_tours "
        "2>/dev/null | mysql -uphpuser -p%s %s 2>/dev/null" % (db, db, STAGING))

    tables = run("mysql -uphpuser -p%s -N -e \"select count(*) from "
                 "information_schema.tables where table_schema='%s';\" 2>/dev/null"
                 % (db, STAGING))
    print("  staging has %s tables" % tables)

    sftp = ssh.open_sftp()
    with sftp.open("/root/stage_check.sql", "w") as handle:
        handle.write(migration)

    print("\napplying %s to staging ..." % path)
    result = run("mysql -uphpuser -p%s %s < /root/stage_check.sql 2>&1 "
                 "| grep -v 'Using a password'; rm -f /root/stage_check.sql"
                 % (db, STAGING))

    if result:
        print("\nFAILED on staging - do not deploy this to production:\n")
        print("  " + result.replace("\n", "\n  "))
        sys.exit(1)

    print("  applied cleanly under production's sql_mode")
    print("\nsafe to run against production.")


if __name__ == "__main__":
    main()
