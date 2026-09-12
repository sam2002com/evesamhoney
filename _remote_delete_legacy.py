#!/usr/bin/env python3
"""Archive then delete a list of legacy files on the server.
Reads filenames (one per line, relative to the document root) from the path
given as argv[1]. Archives them under /root before removing anything."""
import _secrets
import sys
from datetime import datetime

import paramiko

HOST, USER, PW = "supersoko.co.ke", "root", _secrets.ssh_password()
BASE = "/var/www/html/laquete_tours"

rel_paths = [l.strip() for l in open(sys.argv[1]) if l.strip()]
stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
tar = "/root/laquete_legacy_removed_%s.tar.gz" % stamp

ssh = paramiko.SSHClient()
ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
ssh.connect(HOST, username=USER, password=PW, timeout=30)


def run(cmd):
    _, out, err = ssh.exec_command(cmd)
    o = out.read().decode(errors="ignore")
    code = out.channel.recv_exit_status()
    e = err.read().decode(errors="ignore").strip()
    return code, o, e


joined = " ".join(rel_paths)

# Which of them actually exist remotely?
code, o, e = run("cd %s && ls -1 %s 2>/dev/null | wc -l" % (BASE, joined))
print("present on server: %s of %d" % (o.strip(), len(rel_paths)))

code, o, e = run("cd {b} && tar czf {t} --ignore-failed-read {f} 2>/dev/null; ls -lh {t} | awk '{{print $5\"  \"$9}}'".format(
    b=BASE, t=tar, f=joined))
print("archived: " + o.strip())

code, o, e = run("cd %s && rm -f %s && echo removed" % (BASE, joined))
print("delete: " + (o.strip() or e))

code, o, e = run("cd %s/settings && ls -1 *.php | wc -l" % BASE)
print("settings/*.php remaining on server: " + o.strip())
ssh.close()