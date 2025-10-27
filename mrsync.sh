#!/bin/bash

# Configuration
MIRROR_DIR="/mnt/mirror/"
RSYNC_URL="rsync://rsync.kernel.org/pub"
LOG_FILE="/var/log/kernel-mirror-sync.log"

# Create necessary directories for paths
mkdir -p "$(dirname "$LOG_FILE")"
mkdir -p "$(dirname "$MIRROR_DIR")"

# Error handling
set -e  # Exit on error
set -u  # Exit on undefined variable

# Function for error handling
error_handler() {
    echo "Error occurred on line $1" | tee -a "$LOG_FILE"
    echo "Error occurred. Check $LOG_FILE for details."
    exit 1
}

trap 'error_handler $LINENO' ERR

# Function to detect package manager and install packages
install_package() {
    local package=$1
    echo "Attempting to install $package..."
    
    if command -v apt-get &> /dev/null; then
         apt-get update &&  apt-get install -y "$package"
    elif command -v yum &> /dev/null; then
         yum install -y "$package"
    elif command -v dnf &> /dev/null; then
         dnf install -y "$package"
    elif command -v pacman &> /dev/null; then
         pacman -S --noconfirm "$package"
    elif command -v zypper &> /dev/null; then
         zypper install -y "$package"
    elif command -v apk &> /dev/null; then
         apk add "$package"
    else
        echo "Error: No supported package manager found. Please install $package manually."
        return 1
    fi
    
    return 0
}

# Check if rsync is installed
if ! command -v rsync &> /dev/null; then
    echo "rsync is not installed. Attempting to install..." | tee -a "$LOG_FILE"
    if install_package rsync; then
        echo "rsync installed successfully." | tee -a "$LOG_FILE"
    else
        echo "Error: Failed to install rsync. Please install it manually and re-run this script." | tee -a "$LOG_FILE"
        exit 1
    fi
fi

# Check if cron is available (for scheduling)
if ! command -v crontab &> /dev/null; then
    echo "crontab is not installed. Attempting to install cron..." | tee -a "$LOG_FILE"
    if install_package cron || install_package cronie; then
        echo "cron installed successfully." | tee -a "$LOG_FILE"
    else
        echo "Warning: Failed to install cron. Automatic scheduling will be skipped." | tee -a "$LOG_FILE"
    fi
fi
# Create mirror directory if it doesn't exist
mkdir -p "$MIRROR_DIR"

# Function to perform sync
sync_mirror() {
    echo "Starting kernel.org mirror sync at $(date)" | tee -a "$LOG_FILE"
    
    rsync -avzH --delete \
        --info=progress2 \
        --safe-links \
        "$RSYNC_URL" \
        "$MIRROR_DIR" 2>&1 | tee -a "$LOG_FILE"
    
    echo "Finished sync at $(date)" | tee -a "$LOG_FILE"
    echo "----------------------------------------" >> "$LOG_FILE"
}

# Perform initial sync
sync_mirror

# Add to crontab for daily sync at 2 AM
(crontab -l 2>/dev/null; echo "0 2 * * * $(readlink -f $0)") | crontab -

echo "Mirror setup complete. Daily sync scheduled for 2 AM."
echo "Mirror location: $MIRROR_DIR"
echo "Log file: $LOG_FILE"
