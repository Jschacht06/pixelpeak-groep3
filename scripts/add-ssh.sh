
#!/bin/bash

set -e

read -rp "Paste your SSH public key: " SSH_KEY

if [[ ! "$SSH_KEY" =~ ^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp[0-9]+) ]]; then
    echo "Invalid SSH public key."
    exit 1
fi

mkdir -p ~/.ssh
chmod 700 ~/.ssh

touch ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys

if grep -Fxq "$SSH_KEY" ~/.ssh/authorized_keys; then
    echo "Key already exists."
else
    echo "$SSH_KEY" >> ~/.ssh/authorized_keys
    echo "SSH key added successfully!"
fi
