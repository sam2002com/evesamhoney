#!/usr/bin/env python3
"""Render portal pages on the SERVER via PHP CLI to confirm they don't fatal.
The probe forges a director session, so it is written to /root (outside the web
root) and deleted immediately afterwards."""
import _secrets
import sys

import paramiko

HOST, USER, PW = "supersoko.co.ke", "root", _secrets.ssh_password()
BASE = "/var/www/html/laquete_tours"
REMOTE_PROBE = "/root/_portal_probe.php"

acts = sys.argv[1:] or ["dashboard"]

probe = open(r"C:\Users\Admin\StudioProjects\laquetesafaris\portal_probe.php",
             encoding="utf-8").read()
probe = probe.replace('define("PORTAL", "C:/xampp/htdocs/laquete_tours");',
                      'define("PORTAL", "%s");' % BASE)

ssh = paramiko.SSHClient()
ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
ssh.connect(HOST, username=USER, password=PW, timeout=30)

sftp = ssh.open_sftp()
with sftp.file(REMOTE_PROBE, "w") as fh:
    fh.write(probe)
sftp.close()

try:
    for act in acts:
        _, out, err = ssh.exec_command("cd %s && php %s %s 2>&1 | tail -2" % (BASE, REMOTE_PROBE, act))
        print(out.read().decode(errors="ignore").rstrip())
finally:
    ssh.exec_command("rm -f " + REMOTE_PROBE)[1].channel.recv_exit_status()
    _, out, _ = ssh.exec_command("ls %s 2>&1" % REMOTE_PROBE)
    print("probe removed:", "No such file" in out.read().decode())
ssh.close()