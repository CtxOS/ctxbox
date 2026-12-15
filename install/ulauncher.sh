#!/bin/bash

# Add the 'universe' repository to enable more packages
sudo add-apt-repository universe -y

# Update the package list
sudo apt update

# (Optional) Upgrade installed packages to the latest version
sudo apt update -y
sudo apt install -y "ulauncher"
