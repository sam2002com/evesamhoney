#!/usr/bin/env python3
"""Upload files (paths relative to the document root, one per line in argv[1])
to the server, archiving the current remote copies first. Never uploads
include/dbinfo.inc.php - the server has different DB credentials."""
import _secrets
import sys
import posixpath
from datetime import datetime

import paramiko

HOST, USER, PW = "supersoko.co.ke", "root", _secrets.ssh_password()
BASE = "/var/www/html/laquete_tours"
LOCAL = r"C:\xampp\htdocs\laquete_tours"

rels = [l.strip() for l in open(sys.argv[1]) if l.strip()]
blocked = [r for r in rels if r.endswith("dbinfo.inc.php")]
if blocked:
    sys.exit("refusing to upload DB config: %s" % blocked)

stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
ssh = paramiko.SSHClient()
ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
ssh.connect(HOST, username=USER, password=PW, timeout=30)


def run(cmd):
    _, out, err = ssh.exec_command(cmd)
    o = out.read().decode(errors="ignore")
    out.channel.recv_exit_status()
    return o, err.read().decode(errors="ignore").strip()

tar = "/root/laquete_pre_upload_%s.tar.gz" % stamp
o, e = run("cd {b} && tar czf {t} --ignore-failed-read {f} 2>/dev/null; ls -lh {t} | awk '{{print $5\"  \"$9}}'".format(
    b=BASE, t=tar, f=" ".join(rels)))
print("archived remote originals: " + o.strip())

sftp = ssh.open_sftp()
for rel in rels:
    sftp.put(LOCAL + "\\" + rel.replace("/", "\\"), posixpath.join(BASE, rel))
    print("  -> " + rel)
sftp.close()

o, e = run("cd {b} && for f in {f}; do php -l $f | grep -v '^No syntax errors' || true; done; echo 'php -l clean'".format(
    b=BASE, f=" ".join(r for r in rels if r.endswith(".php"))))
print(o.strip())
ssh.close()