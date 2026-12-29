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

1. Clone the repository:

```cmd
git clone https://github.com/abderrahmane-707/WinTweaks.git
```

2. Open PowerShell as Administrator in the project folder and run:

```powershell
# Run the script, bypassing the execution policy for this process only
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tweak.ps1
```

Or simply run `Run.bat`

---

## ⚠️ Warnings

* Create a **System Restore Point**
* Review each tweak before applying it

---

## 📧 Contact

Email: **k.abderrahmane707@gmail.com**
