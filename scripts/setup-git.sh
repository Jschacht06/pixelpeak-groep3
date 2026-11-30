
#!/bin/bash
set -e

echo "=== Checking dependencies ==="

if ! command -v git &>/dev/null || ! command -v gh &>/dev/null; then
    sudo apt update
fi

if ! command -v git &>/dev/null; then
    echo "Installing Git..."
    sudo apt install -y git
fi

if ! command -v gh &>/dev/null; then
    echo "Installing GitHub CLI..."
    sudo apt install -y gh
fi

echo
echo "=== GitHub CLI authentication ==="

# Ask for the GitHub token without displaying it
read -rsp "GitHub token: " aiops_pat
echo

# Authenticate with GitHub
printf '%s\n' "$aiops_pat" | gh auth login \
    --hostname github.com \
    --git-protocol https \
    --with-token

unset aiops_pat

# Configure Git to use GitHub CLI
gh auth setup-git

# Verify authentication
gh auth status

echo
echo "Git and GitHub authentication configured successfully!"
