#!/usr/bin/env python3
"""
SFTP Deployment Script for LaQuete Safaris Phase 1
Uploads files to server and runs migration
"""

import _secrets
import paramiko
import os
import sys
from pathlib import Path

# Configuration
HOST = "supersoko.co.ke"
USERNAME = "root"
PASSWORD = _secrets.ssh_password()
REMOTE_BASE = "/var/www/html/laquete_tours"

# Files to upload
FILES_TO_UPLOAD = [
    {
        'local': r'appi/find_database.php',
        'remote': f'{REMOTE_BASE}/appi/find_database.php',
        'description': 'Database discovery script'
    },
    {
        'local': r'appi_get_tourism.remote.php',
        'remote': f'{REMOTE_BASE}/appi/get_tourism.php',
        'description': 'Updated tourism endpoints'
    },
    {
        'local': r'appi/deploy_phase1.php',
        'remote': f'{REMOTE_BASE}/appi/deploy_phase1.php',
        'description': 'Deployment migration script'
    },
    {
        'local': r'appi/booking_admin.remote.php',
        'remote': f'{REMOTE_BASE}/appi/booking_admin.php',
        'description': 'Booking admin portal'
    },
    {
        'local': r'migrations/001_add_booking_status_and_tickets.sql',
        'remote': f'{REMOTE_BASE}/migrations/001_add_booking_status_and_tickets.sql',
        'description': 'SQL migration file'
    }
]

def upload_files():
    """Upload files via SFTP"""
    print("=== LaQuete Safaris Phase 1 Deployment ===\n")
    
    try:
        # Create SSH client
        ssh = paramiko.SSHClient()
        ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
        
        print(f"[1/3] Connecting to {HOST}...")
        ssh.connect(HOST, username=USERNAME, password=PASSWORD, timeout=30)
        print("✓ Connected\n")
        
        # Open SFTP session
        sftp = ssh.open_sftp()
        print("[2/3] Uploading files...\n")
        
        for file_info in FILES_TO_UPLOAD:
            local_path = file_info['local']
            remote_path = file_info['remote']
            description = file_info['description']
            
            # Check if local file exists
            if not os.path.exists(local_path):
                print(f"✗ Local file not found: {local_path}")
                continue
            
            try:
                # Create remote directory if needed
                remote_dir = os.path.dirname(remote_path)
                try:
                    sftp.stat(remote_dir)
                except IOError:
                    # Directory doesn't exist, create it
                    parts = remote_dir.split('/')
                    for i in range(len(parts)):
                        path = '/'.join(parts[:i+1])
                        if path:
                            try:
                                sftp.stat(path)
                            except IOError:
                                sftp.mkdir(path)
                                print(f"  Created directory: {path}")
                
                # Upload file
                sftp.put(local_path, remote_path)
                print(f"✓ {description}")
                print(f"  {local_path} → {remote_path}\n")
                
            except Exception as e:
                print(f"✗ Failed to upload {description}: {e}\n")
        
        print("[3/3] Running migration and verification...\n")

        commands = [
            ("Database discovery", f"cd {REMOTE_BASE} && php appi/find_database.php"),
            ("Migration runner", f"cd {REMOTE_BASE} && php appi/deploy_phase1.php"),
        ]

        for label, cmd in commands:
            print(f"Running {label}...\n")
            stdin, stdout, stderr = ssh.exec_command(cmd)
            output = stdout.read().decode('utf-8', errors='ignore')
            error = stderr.read().decode('utf-8', errors='ignore')
            exit_code = stdout.channel.recv_exit_status()

            if output:
                print(output)
            if error:
                print("STDERR:", error)

            if exit_code != 0:
                print(f"\n✗ {label} failed with exit code {exit_code}")
                sftp.close()
                ssh.close()
                return False
        
        sftp.close()
        ssh.close()
        
        print("\n=== Deployment Complete ===")
        print("Status: SUCCESS")
        print("Files uploaded and migration/verification executed.")
        return True
        
    except Exception as e:
        print(f"\n✗ Deployment failed: {e}")
        return False

if __name__ == "__main__":
    success = upload_files()
    sys.exit(0 if success else 1)
