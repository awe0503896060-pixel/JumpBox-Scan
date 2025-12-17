# JumpBox Scan: Automated Anonymity & Remote Reconnaissance

## 🛡️ Project Overview
JumpBox Scan is a Bash-based automation tool designed to enforce OpSec best practices during reconnaissance operations. It automates the process of routing local traffic through Tor, connecting to a remote Jump Box (VPS), and executing scans against targets.

[cite_start]The script ensures that the user operates anonymously while maintaining functionality and traceability through detailed auditing logs[cite: 5, 7].

## 🚀 Key Features
* **Automated Anonymity:** Automatically checks your public IP. [cite_start]If you are in a "restricted" or non-secure location, it activates a Transparent Proxy using **Kalitorify** (Tor iptables)[cite: 40, 41].
* [cite_start]**Remote Jump Box Execution:** Establishes a secure SSH connection to a remote VPS (e.g., DigitalOcean) to serve as the scanning origin[cite: 66, 72].
* [cite_start]**Tool Orchestration:** Automatically checks for and installs `nmap` and `whois` on the remote server if they are missing[cite: 98, 99].
* [cite_start]**Local Result Aggregation:** Executes scans remotely but pipes the output directly to a local `scan_results` directory[cite: 140, 151].
* [cite_start]**Audit Logging:** Every action, from connection attempts to tool installation, is timestamped and logged to `audit_log.txt`[cite: 136, 138].
* [cite_start]**Automatic Cleanup:** Restores the system to "Clearnet" mode (stops Tor, resets iptables) upon completion or error[cite: 153, 161].

## 🛠️ Prerequisites
* [cite_start]**OS:** Kali Linux or Debian-based system[cite: 2].
* **Root Privileges:** The script requires `sudo` to manipulate network interfaces and iptables.
* **Remote VPS:** A server with SSH access (SSH Key authentication recommended).

## ⚙️ Installation & Usage
1.  **Clone the Repository:**
    ```bash
    git clone [https://github.com/YourUsername/JumpBox-Scan.git](https://github.com/YourUsername/JumpBox-Scan.git)
    cd JumpBox-Scan
    ```
2.  **Make Executable:**
    ```bash
    chmod +x Jump_Box_Scan.sh
    ```
3.  **Run the Script:**
    ```bash
    sudo ./Jump_Box_Scan.sh
    ```
4.  **Follow the Prompts:**
    * Enter the country code you wish to avoid (e.g., your real location).
    * Enter the Remote Server IP and User.
    * Enter the path to your SSH Private Key.
    * Enter the Target IP to scan.

## 📝 Workflow Logic
1.  [cite_start]**Environment Check:** Installs dependencies (`curl`, `jq`, `tor`, `kalitorify`) if missing[cite: 10, 30].
2.  **Anonymity Enforcement:** Checks current IP. [cite_start]If it matches the "Avoid" location, it starts Kalitorify to route traffic through Tor[cite: 53].
3.  **Connection:** Connects to the remote VPS using SSH keys.
4.  **Reconnaissance:**
    * Checks for `whois` and `nmap` on the remote VPS.
    * Runs `whois` against the target.
    * Runs `nmap` against the target.
5.  [cite_start]**Cleanup:** Disengages Tor and resets network settings[cite: 158].

## ⚠️ Disclaimer
This tool is for educational and authorized testing purposes only. Ensure you have permission to scan the target network.
