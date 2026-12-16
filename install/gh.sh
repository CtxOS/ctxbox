#!/usr/bin/env bash
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o githubcli-archive-keyring.gpg &&
gpg --dry-run --import --import-options import-show githubcli-archive-keyring.gpg &&
sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null <<EOF
deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main
EOF
sudo mv githubcli-archive-keyring.gpg /usr/share/keyrings/githubcli-archive-keyring.gpg &&
sudo chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg &&
sudo apt update
# The -y flag auto-confirms installation; remove it if you want to review changes before installing
sudo apt install gh -y
sudo apt update
sudo apt install gh -y
