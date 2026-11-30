#!/bin/bash

set -e

if [[ $EUID -ne 0 ]]; then
    echo "Please run this script as root (sudo)."
    exit 1
fi

read -rp "Enter username: " USERNAME
read -rp "Paste SSH public key: " SSH_KEY

# Validate username
if [[ ! "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
    echo "Invalid username."
    exit 1
fi

# Validate SSH key
if [[ ! "$SSH_KEY" =~ ^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp[0-9]+) ]]; then
    echo "Invalid SSH public key."
    exit 1
fi

# Create user if needed
if id "$USERNAME" &>/dev/null; then
    echo "User $USERNAME already exists."
else
    useradd -m -s /bin/bash "$USERNAME"
    echo "User $USERNAME created."
fi

# Set password
echo "Set password for $USERNAME:"
passwd "$USERNAME"

# Add user to the admin groups:
#   sudo       -> may run commands as root
#   ssh-admins -> may log in over SSH and work in /opt/pixelpeak-groep3
#   docker     -> may run docker commands (only once Docker is installed)
groupadd -f ssh-admins
usermod -aG sudo,ssh-admins "$USERNAME"
if getent group docker &>/dev/null; then
    usermod -aG docker "$USERNAME"
fi

# Configure SSH
USER_HOME=$(getent passwd "$USERNAME" | cut -d: -f6)

mkdir -p "$USER_HOME/.ssh"
touch "$USER_HOME/.ssh/authorized_keys"

# Add SSH key if it doesn't already exist
if grep -Fxq "$SSH_KEY" "$USER_HOME/.ssh/authorized_keys"; then
    echo "SSH key already exists."
else
    echo "$SSH_KEY" >> "$USER_HOME/.ssh/authorized_keys"
fi

# Set permissions and ownership
chown -R "$USERNAME":"$(id -gn "$USERNAME")" "$USER_HOME/.ssh"
chmod 700 "$USER_HOME/.ssh"
chmod 600 "$USER_HOME/.ssh/authorized_keys"

echo "Successfully configured $USERNAME!"
echo "Groups: $(id -nG "$USERNAME")"
echo "SSH access and sudo privileges are ready."
echo "Also run as $USERNAME once: git config --global --add safe.directory /opt/pixelpeak-groep3"
