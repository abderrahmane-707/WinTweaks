# 🛠️ WinTweaks

Powerful Windows optimization and maintenance toolkit designed to improve performance,
strengthen privacy, and enhance security through a centralized command-line interface.

---

## ✨ Features

| Section | Highlights |
|---|---|
| **Performance** | Services, scheduled tasks, boot tweaks, cleanup, power plans, hardware info |
| **Security** | Telemetry, privacy cleanup, Windows Update, hardening, Group Policy |
| **Network** | Network reset, DNS switching, Wi-Fi password export |
| **Packages** | Install, update and remove software with Chocolatey; remove Microsoft Store apps |
| **Customization** | File Explorer, theme, context menu, notifications |
| **System** | Restore points, registry backup, system and activate Windows |
| **Tools** | SFC, DISM, CHKDSK, memory diagnostics |
| **Other** | Run the Chris Titus tool, delete script data |

---

## 📋 Requirements

| Requirement | Details |
|-------------|---------|
| **Operating System** | Windows 10 or 11 |
| **PowerShell** | Windows PowerShell 5.1 or later |
| **Privileges** | Administrator (required) |
| **Architecture** | A 64-bit PowerShell window on 64-bit systems |

---

## 🚀 Usage

1. TURN OFF your antivirus protections (e.g. Windows Defender...)

2. Clone the repository:

```cmd
git clone https://github.com/abderrahmane-707/WinTweaks.git
```

3. Open PowerShell as Administrator in the project folder and run:

```powershell
# Run the script, bypassing the execution policy for this process only
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tweak.ps1
```

Or simply run `Run.bat`

---

## 📁 Project Structure

```text
WinTweaks/
├── 📜 Tweak.ps1
├── 📜 Run.bat
└── 📂 Files/
    ├── 📂 Common/
    ├── 📂 Customization/
    ├── 📂 Network/
    ├── 📂 Other/
    ├── 📂 Packages/
    ├── 📂 Performance/
    ├── 📂 Security/
    ├── 📂 System/
    └── 📂 Tools/
```

---

## 🗂️ Logs and Backups

Logs, exports and backups are stored in `%ProgramData%\WinTweaks`.

---

## ⚠️ Warnings

* Create a **System Restore Point**
* Review each tweak before applying it

---

## 📧 Contact

Email: **k.abderrahmane707@gmail.com**
