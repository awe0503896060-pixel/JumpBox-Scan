#!/bin/bash

# ------------------------------------------------------------------------------------------
# Script Name:    Automated Anonymity & Remote Reconnaissance Ops
# Author:         Avishai Wietschner Eliad
# Role:           Cyber Defense Student / Junior SOC Analyst
# Created:        November 2025
# Environment:    Kali Linux / Debian-based Systems
# Description:    Automates OpSec (Tor/Kalitorify) and remote recon (SSH Jump Box).
# ------------------------------------------------------------------------------------------

# <<< CONFIGURATION: LOGGING >>>

LOG_FILE="audit_log.txt"

# <<< 3.2 Logging Setup >>>
log_enter() {
    local timestamp=$(date "+%Y-%m-%d %H:%M:%S")
    echo "[$timestamp] $1" | tee -a "$LOG_FILE"
}

# <<< Root Check >>>
if [ "$(id -u)" -ne 0 ]; then
   log_enter "[Error] The script must run as root (sudo). Exiting"
   exit 1
fi

log_enter "<<< Script Started >>>"

# <<< 1.1 & 1.2 Installation Function >>>
install_app() {
    APP_NAME=$1
    if dpkg -s "$APP_NAME" &> /dev/null; then
        log_enter "[OK] $APP_NAME is already installed."
    else
        log_enter "[*] Installing $APP_NAME..."
        sudo apt-get update &> /dev/null
        sudo apt-get install -y "$APP_NAME" &> /dev/null
    fi
}

# <<< 1.1 & 1.2 & 1.3 Install Kalitorify >>>
KALITORIFY_DIR="/opt/kalitorify"
install_KALITORIFY() {
    if ! command -v kalitorify &> /dev/null; then
        log_enter "[*] Installing Kalitorify..."
        install_app "git"
        install_app "make"
        install_app "curl"

        if [ ! -d "$KALITORIFY_DIR" ]; then
            git clone https://github.com/brainfucksec/kalitorify.git "$KALITORIFY_DIR"
        fi
        
        if [ -d "$KALITORIFY_DIR" ]; then
            cd "$KALITORIFY_DIR"
            sudo make install &> /dev/null
        fi
    else
        log_enter "[OK] Kalitorify is already installed."
    fi
}

# <<< 1.1 & 1.2 Install tools >>>
install_app "curl"
install_app "jq"
install_app "tor"
install_KALITORIFY

# ==========================================
# UNIVERSAL CONFIGURATION (User Inputs)
# ==========================================

echo -e "\n\e[1;34m<<< OPERATION CONFIGURATION >>>\e[0m"

# 1. Get the Location to Avoid (Universal Anonymity)
read -p "[?] Enter the 2-letter Country Code to avoid (e.g., IL, US, CN): " REAL_LOCATION
if [ -z "$REAL_LOCATION" ]; then
    echo "[!] No country entered. Defaulting to 'IL'."
    REAL_LOCATION="IL"
fi

# 2. Get Remote Server Details (Universal Jump Box)
read -p "[?] Enter Remote Server IP: " REMOTE_SERVER
read -p "[?] Enter Remote User (Default: root): " REMOTE_USER
REMOTE_USER=${REMOTE_USER:-root} # Sets default to root if empty

# 3. Get SSH Key Path (Universal Security)
read -p "[?] Enter path to SSH Private Key (Default: ~/.ssh/id_rsa): " SSH_KEY_PATH
SSH_KEY_PATH=${SSH_KEY_PATH:-$HOME/.ssh/id_rsa} # Sets default path if empty

# 4. Get Target
read -p "[?] Enter Target IP to scan: " TARGET_IP

echo -e "\e[1;32m[OK] Configuration Loaded.\e[0m\n"

# <<< Anonymity Functions >>>

start_anonymity() {
    log_enter "<<< Activating Anonymity via Tor (Kalitorify)... >>>"
    
    # 1. Stop tor before start
    log_enter "[*] Stopping existing Tor service to prevent conflicts..."
    sudo systemctl stop tor
    sudo pkill -f tor # Kill any lingering processes
    sleep 2

    # 2. Activate Transparent Proxy
    sudo kalitorify --tor > /dev/null 2>&1
    
    # 3. Wait for Tor circuit
    log_enter "Waiting 15 seconds for Tor circuit..."
    sleep 15
    
    # 4. Verify IP (Retry logic)
    for i in {1..3}; do
        CURRENT_COUNTRY=$(curl -s --connect-timeout 10 https://ipapi.co/country/)
        
        # Check against the User's Real Location variable
        if [ "$CURRENT_COUNTRY" != "$REAL_LOCATION" ] && [ -n "$CURRENT_COUNTRY" ]; then
             echo -e "\e[32m[+] Success! Country is now: $CURRENT_COUNTRY\e[0m"
             log_enter "[SUCCESS] Anonymity activated. Spoofed Country: $CURRENT_COUNTRY"
             kalitorify --ipinfo
             return 0
        fi
        echo "Still detecting $REAL_LOCATION... retrying ($i/3)..."
        sleep 5
    done
    
    # If failed
    log_enter "[CRITICAL FAILURE] Kalitorify failed. You need to be anonymous manual. Exiting"
    stop_anonymity
    exit 1
}

stop_anonymity() {	
    log_enter " <<< Reverting system to Normal Mode (Clearnet)... >>>"
    
    # Try to clean up gracefully
    kalitorify --clearnet
    
    # Force restart of network manager to fix DNS if kalitorify crashed
    sudo systemctl restart NetworkManager
    
    sleep 2
    log_enter "[OK] System reverted to Clearnet."
}

# <<< Execution Start >>>

log_enter "Checking network anonymity..."
CURRENT_COUNTRY=$(curl -s --connect-timeout 5 https://ipapi.co/country/)

if [ "$CURRENT_COUNTRY" == "$REAL_LOCATION" ]; then
    echo -e "\e[31m[!] ALERT: Not anonymous ($CURRENT_COUNTRY). Starting protection...\e[0m"
    start_anonymity
else
    echo -e "\e[32m[+] You are already anonymous.\e[0m"
    log_enter "[OK] Already anonymous."
    log_enter "current country : $CURRENT_COUNTRY"
fi

# <<< 1.5 & 2.1 Remote Jump >>>

echo "------------------------------------------------"
echo "Connecting to $REMOTE_USER@$REMOTE_SERVER..."

# Verify Key Exists
if [ ! -f "$SSH_KEY_PATH" ]; then
    log_enter "[ERROR] SSH Key not found at $SSH_KEY_PATH"
    stop_anonymity
    exit 1
fi

# Universal SSH Command (Uses Key, No Password)
SSH_CMD="ssh -i $SSH_KEY_PATH -o BatchMode=yes -o StrictHostKeyChecking=no $REMOTE_USER@$REMOTE_SERVER"

# Check basic connectivity and get information about remote
log_enter "[*] Fetching remote server details..."
SERVER_INFO=$($SSH_CMD 'echo "IP: $(curl -s https://ifconfig.co/ip)"; echo "Country: $(curl -s https://ifconfig.co/country-iso)"; echo "Uptime: $(uptime -p)"')

if [ $? -eq 0 ]; then
    log_enter "[SUCCESS] Connected to remote server."
    echo -e "\n--- Remote Server Information ---"
    echo "$SERVER_INFO"
    echo "---------------------------------"
    log_enter "Remote Info: $(echo $SERVER_INFO | tr '\n' ' | ')"
    mkdir -p "scan_results"
    
    # <<< 2.2 & 3.1 CHECK TOOL 1 INSTALL & RUN: WHOIS >>>
    log_enter "[*] Checking 'whois' on remote server..."
    $SSH_CMD "command -v whois" &> /dev/null
    
    # If check failed (exit code != 0), install it
    if [ $? -ne 0 ]; then
        log_enter "[WARNING] 'whois' missing. Installing remotely..."
        echo "[+] Installing whois on remote server..."
        $SSH_CMD "apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y whois" &> /dev/null
    fi
    
    # Double check and run
    $SSH_CMD "command -v whois" &> /dev/null
    if [ $? -eq 0 ]; then
        echo "[+] Running Remote Whois..."
        $SSH_CMD "whois $TARGET_IP" > "scan_results/whois_$TARGET_IP.txt"
        log_enter "[SUCCESS] Whois scan completed."
    else
        log_enter "[ERROR] Failed to install/run whois on remote."
    fi

    # <<< 2.3 & 3.1 CHECK TOOL 2 INSTALL & RUN: NMAP >>>
    log_enter "[*] Checking 'nmap' on remote server..."
    $SSH_CMD "command -v nmap" &> /dev/null
    
    # If check failed, install it
    if [ $? -ne 0 ]; then
        log_enter "[WARNING] 'nmap' missing. Installing remotely..."
        echo "[+] Installing nmap on remote server..."
        $SSH_CMD "apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y nmap" &> /dev/null
    fi
    
    # Double check and run
    $SSH_CMD "command -v nmap" &> /dev/null
    if [ $? -eq 0 ]; then
        echo "[+] Running Remote Nmap..."
        $SSH_CMD "nmap -F $TARGET_IP" > "scan_results/nmap_$TARGET_IP.txt"
        log_enter "[SUCCESS] Nmap scan completed."
    else
        log_enter "[ERROR] Failed to install/run nmap on remote."
    fi

else
    log_enter "[ERROR] Could not connect to remote server. Check credentials/IP. Exiting"
    stop_anonymity
    exit 1
fi

# <<< Cleanup >>>
stop_anonymity
log_enter "Check 'scan_result' DIR for logs" 
log_enter "\n[+]    <<<< F I N I S H >>>>"