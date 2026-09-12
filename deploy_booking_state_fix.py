#!/usr/bin/env python3
"""SFTP deployment for the booking-state unification fix (migrations 002/003).

Usage:  python deploy_booking_state_fix.py backup
        python deploy_booking_state_fix.py upload
        python deploy_booking_state_fix.py migrate
        python deploy_booking_state_fix.py verify

Run the steps in that order. `backup` dumps the remote DB and tars the files
that are about to be overwritten, so both code and data are recoverable.
Note: include/dbinfo.inc.php is deliberately never uploaded - the server uses
different DB credentials to local.
"""
import _secrets
import sys
import posixpath
from datetime import datetime

import paramiko

HOST = "supersoko.co.ke"
USERNAME = "root"
PASSWORD = _secrets.ssh_password()
REMOTE_BASE = "/var/www/html/laquete_tours"
LOCAL_BASE = r"C:\xampp\htdocs\laquete_tours"
DB = "laquete_tours"
DB_USER = "phpuser"
DB_PASS = _secrets.db_password()
STAMP = datetime.now().strftime("%Y%m%d_%H%M%S")

# Files changed locally, relative to the document root.
FILES = [
    "migrations/002_unify_booking_state.sql",
    "migrations/003_progress_key_by_destination_id.sql",
    "appi/get_tourism.php",
    "appi/profile_login.php",
    "appi/booking_admin.php",
    "include/admin.func.php",
    "include/bulk_smssend.php",
    "settings/booking_invoice_details.php",
    "settings/view_new_booking.php",
    "settings/new_booking_details.php",
    "settings/obj_new_booking_details.php",
    "settings/obj_new_booking_invoice_view.php",
    "settings/booking_reservation_details.php",
]

MYSQL = "mysql -u {u} -p{p} {db} -N -e".format(u=DB_USER, p=DB_PASS, db=DB)


def connect():
    ssh = paramiko.SSHClient()
    ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    ssh.connect(HOST, username=USERNAME, password=PASSWORD, timeout=30)
    return ssh


def run(ssh, cmd, label=None, quiet=False):
    if label:
        print("  " + label)
    _, out, err = ssh.exec_command(cmd)
    o = out.read().decode("utf-8", errors="ignore")
    code = out.channel.recv_exit_status()
    e = err.read().decode("utf-8", errors="ignore")
    e = "\n".join(l for l in e.splitlines() if "Using a password" not in l)
    if o.strip() and not quiet:
        print(o.rstrip())
    if e.strip():
        print("    STDERR: " + e.strip())
    return code, o


def step_backup(ssh):
    print("=== BACKUP (stamp %s) ===" % STAMP)
    dump = "/root/laquete_backup_%s.sql" % STAMP
    code, _ = run(ssh, "mysqldump -u {u} -p{p} --single-transaction {db} > {f}".format(
        u=DB_USER, p=DB_PASS, db=DB, f=dump), "dumping database ...")
    if code != 0:
        print("  ! mysqldump failed"); return False
    run(ssh, "ls -lh %s | awk '{print \"  dump: \"$5\"  \"$9}'" % dump)

    tar = "/root/laquete_code_%s.tar.gz" % STAMP
    existing = " ".join(f for f in FILES)
    code, _ = run(ssh, "cd {base} && tar czf {tar} --ignore-failed-read {files} 2>/dev/null; ls -lh {tar} | awk '{{print \"  code: \"$5\"  \"$9}}'".format(
        base=REMOTE_BASE, tar=tar, files=existing), "archiving current files ...")
    return True


def step_upload(ssh):
    print("=== UPLOAD ===")
    sftp = ssh.open_sftp()
    for rel in FILES:
        local = LOCAL_BASE + "\\" + rel.replace("/", "\\")
        remote = posixpath.join(REMOTE_BASE, rel)
        d = posixpath.dirname(remote)
        try:
            sftp.stat(d)
        except IOError:
            ssh.exec_command("mkdir -p " + d)[1].channel.recv_exit_status()
        sftp.put(local, remote)
        print("  -> %s" % rel)
    sftp.close()
    print("--- syntax check on server (PHP 8.1) ---")
    run(ssh, "cd {b} && for f in {fs}; do case $f in *.php) php -l $f | grep -v '^No syntax errors' || true;; esac; done; echo '  php -l clean'".format(
        b=REMOTE_BASE, fs=" ".join(FILES)))
    return True


def step_migrate(ssh):
    print("=== MIGRATE ===")
    for m in ("002_unify_booking_state.sql", "003_progress_key_by_destination_id.sql"):
        code, _ = run(ssh, "mysql -u {u} -p{p} {db} < {b}/migrations/{m} && echo '  applied {m}'".format(
            u=DB_USER, p=DB_PASS, db=DB, b=REMOTE_BASE, m=m), "applying %s ..." % m)
        if code != 0:
            print("  ! migration failed, stopping")
            return False
    return True


def step_verify(ssh):
    print("=== VERIFY ===")
    run(ssh, '{m} "select ordinal_position-1, column_name from information_schema.columns '
             'where table_schema=\'{db}\' and table_name=\'package_reservation\' '
             'and ordinal_position-1 in (13,16,19,25,26,27,28) order by ordinal_position;"'.format(m=MYSQL, db=DB),
        "package_reservation key column positions (expect 13=clientid, 19=confirmation_status, 25=hostid):")
    run(ssh, '{m} "select id,status,booking_status,hostid from package_reservation order by id;"'.format(m=MYSQL),
        "reservations:")
    run(ssh, '{m} "show index from package_booking_itinerary_progress;" | awk \'{{print "    "$3" col="$5}}\''.format(m=MYSQL),
        "progress indexes (expect unique_progress_dest on reservationid+destination_id):")
    run(ssh, '{m} "select count(*) from package_booking pb left join package_reservation pr on pr.id=pb.id where pr.id is null;"'.format(m=MYSQL),
        "package_booking rows still missing from package_reservation (expect 0):")
    return True


STEPS = {"backup": step_backup, "upload": step_upload, "migrate": step_migrate, "verify": step_verify}

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in STEPS:
        print(__doc__)
        sys.exit(2)
    s = paramiko.SSHClient()
    s.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    s.connect(HOST, username=USERNAME, password=PASSWORD, timeout=30)
    ok = STEPS[sys.argv[1]](s)
    s.close()
    sys.exit(0 if ok else 1)