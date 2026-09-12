#!/usr/bin/env python3
"""Back up the remote DB, then run the migration files named in argv (in order)."""
import _secrets
import sys
from datetime import datetime

import paramiko

HOST, USER, PW = "supersoko.co.ke", "root", _secrets.ssh_password()
BASE = "/var/www/html/laquete_tours"
DB, DBU, DBP = "laquete_tours", "phpuser", _secrets.db_password()

ssh = paramiko.SSHClient()
ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
ssh.connect(HOST, username=USER, password=PW, timeout=30)


def run(cmd):
    _, out, err = ssh.exec_command(cmd)
    o = out.read().decode(errors="ignore")
    code = out.channel.recv_exit_status()
    e = "\n".join(l for l in err.read().decode(errors="ignore").splitlines()
                  if "Using a password" not in l)
    return code, o, e.strip()

stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
dump = "/root/laquete_backup_%s.sql" % stamp
code, o, e = run("mysqldump -u {u} -p{p} --single-transaction {db} > {f} && ls -lh {f} | awk '{{print $5\"  \"$9}}'".format(
    u=DBU, p=DBP, db=DB, f=dump))
if code != 0:
    sys.exit("backup failed: " + e)
print("backup: " + o.strip())

for m in sys.argv[1:]:
    code, o, e = run("mysql -u {u} -p{p} {db} < {b}/migrations/{m}".format(
        u=DBU, p=DBP, db=DB, b=BASE, m=m))
    print(("applied " if code == 0 else "FAILED  ") + m + ((" :: " + e) if e else ""))
    if code != 0:
        sys.exit(1)
ssh.close()
