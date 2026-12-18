# TBOK Windows Performance Optimizer

<p align="center">
<img src="https://github.com/TheBeardofKnowledge/TBOK-Win11Optimizer/blob/main/TBOK1.8.1menu.png" />
</p>


A business-ready, hardware-aware and edition-aware Windows 10 and Windows 11 configuration and cleanup script for personal PCs and managed workstations.

It changes Windows settings, policies, services and per-user preferences to reduce background activity and resource use, improve privacy, and tune gaming and workstation responsiveness. Configuration changes are recorded before they are applied so they can be undone. Cleanup deletions, WinGet updates and DISM component cleanup cannot be undone; see Known limitations.

**Current version:** 1.8.1 - see the [release notes](https://github.com/TheBeardofKnowledge/TBOK-Win11Optimizer/blob/main/1.8.1%20Release%20Notes.md) and [changelog](https://github.com/TheBeardofKnowledge/TBOK-Win11Optimizer/blob/main/1.8.1%20Changelog.md).

Two versions are available:
1. **Standalone batch file:** `TBOKwinOptimizer.bat`. Use it on your own PC, keep it on a USB drive, or use it when Intune isn't available to you.
2. **Intune deployment files** for enterprise business use (`Intune` folder).

---

## Why this exists - NOT another standard debloat script

If you haven't noticed, Windows 11 is not fully optimized. In fact, it needs tuning. It's not your computer, it's Microsoft's failure to streamline their OS fast enough for modern hardware. But there's hope... the devs left us ways to do it, you just have to RTFM and change it. Yes, this also applies to LTSC versions, including IoT. The parts that don't apply are skipped or fail gracefully, but about majority still applies.

You see, most debloat tools* only change the user account you ran them with... but Windows made a lot of "bloat" settings per-user. I love tools like the CTT WinUtil, Raphire's Win11Debloat, and Belim's FlyByOOBE or CrapFixer, but when you work with hundreds of computers like I do, you're not going to configure these options by hand on each PC, for each user. That's extremely inefficient and time consuming... and you're definitely NOT going to IRM a GitHub script in an enterprise environment, right?! RIGHT!?

This is a problem for custom PC builders and IT people: they tune a PC after install, but when a new person signs in with their own account, all the bad settings and bloat come back.

So let's fix that and make it straightforward to apply, with the known limitations documented below.**

TBOK applies per-user settings to every eligible existing profile **and** to the Default profile, so future accounts get them too. Service and special profiles are excluded.


---

## Requirements

- Windows 10 or Windows 11 (including LTSC and IoT)
- Windows PowerShell 5.1 (built into Windows)
- Administrator rights (the script asks to elevate itself)
- For `/REMOTE` and `/REMOTELIST`: the target PC must accept WinRM (WS-Management) connections, and your account must be an administrator on it

## Quick start

1. Download `TBOKwinOptimizer.bat` from the [latest release](../../releases/latest). You can verify it against the SHA-256 digest GitHub shows for the file.
2. Save it to a **local folder**, for example `C:\TBOK`. right-click on the file, select properties, check "unblock".
3. Just double-click it and accept the elevation prompt, or Right-click it and choose **Run as administrator**, or j.
4. Start with **1. Audit** to see what would change. Nothing is modified in Audit, it is a dry-run.
5. Choose **2. Optimize**, and optionally **3. Gaming Optimizations**.
6. Restart when prompted.

### Main menu

| Key | Option |
|---|---|
| 1 | Audit - (dry-run) read-only check of what would change |
| 2 | Optimize system |
| 3 | Gaming Optimizations |
| 4 | Tools - Cleanup, updates and preferences |
| 5 | Undo / Restore |
| 6 | Exit |

### Tools menu

| Key | Option |
|---|---|
| 1 | Check for TBOKwinOptimizer updates |
| 2 | Run the BeardSweeper Disk Cleanup routine |
| 3 | Update apps using WinGet |
| 4 | Run a Windows Repair procedure (coming in a future release) |
| **Change Windows Preferences** | |
| 5 | Change the Windows 11 right-click context menu (Classic, Original or New) |
| 6 | Enable/Disable detailed Startup and Shutdown messages |
| 7 | Change File Explorer start page (This PC or Home) |
| 8 | Enable/Disable taskbar End Task right-click option |
| 9 | Enable/Disable AutoEndTasks - force-close at sign-out |
| 0 | Return to main menu |

Preference changes made in Tools are included in **Undo Optimize**.

---

## Command-line switches

Run without the menu for automation, scripts or deployment tools. Switches can be combined and run in this order: Audit, Optimize, Cleanup, Gaming, WinGet, Undo.

| Switch | What it does |
|---|---|
| `/AUDIT` | Read-only audit. Nothing is changed. |
| `/OPTIMIZE` | System and per-user optimization and debloat |
| `/GAMING` | Gaming optimizations |
| `/CLEANUP` | BeardSweeper disk cleanup (no prompts; optional items are skipped) |
| `/WINGET` | Update installed apps with WinGet |
| `/UNDO` | Restore every original setting TBOK captured (Undo All) |
| `/RESTART` | Restart after all requested operations succeed |
| `/NEWLOG` | Start a new log file instead of appending to the existing one |
| `/ALLOWFORCECLOSE` | Opt in to AutoEndTasks, which can close apps at sign-out without a save prompt |
| `/RESETEXPLORERVIEWS` | Opt in to resetting per-user File Explorer folder views |
| `/REMOTE <computer>` | Run the requested operations on another PC on the network |
| `/REMOTELIST <file>` | Run them on every PC in a text file (one hostname per line; blank lines and `#` ignored) |

Example:

```
TBOKwinOptimizer.bat /OPTIMIZE /CLEANUP /RESTART /REMOTELIST computers.txt
```

### Remote runs - how does it work?

- Uses WinRM tools built into Windows (must be enabled)
- TBOK copies itself to the target, verifies the copy by SHA-256, checks free disk space, runs there, and brings the logs back to your script folder.
- `/REMOTELIST` runs **3 computers at a time** by default. Set the `TBOK_REMOTEJOBS` environment variable to change it.
- Timeouts can be adjusted with `TBOK_REMOTETARGETTIMEOUT`, `TBOK_REMOTETIMEOUT` and `TBOK_REMOTELISTTOTALTIMEOUT`.
- Each run gets a folder `TBOK-RemoteRuns\<run ID>` with a summary and per-computer results.
- `/AUDIT` and `/UNDO` work remotely. Each target uses its own local Undo package.

---

## Undo / Restore - newly added in v1.8.0

Before TBOK changes a setting, it records that setting's **original** value. Running Optimize or Gaming again never overwrites the first value it recorded, so recorded configuration settings can be returned to their state before TBOK.

TBOK builds a machine-specific Undo package under `%ProgramData%\TBOK\Undo\Original`. It is locked to that PC, restricted to SYSTEM and Administrators, and checked against a SHA-256 hash before it runs.

From **main menu 5** you can choose:
- **Undo Optimize** - Optimize and Tools menu changes
- **Undo Gaming** - Gaming changes
- **Undo All** - everything TBOK captured (this is what `/UNDO` runs)
- Open Windows System Restore

Undo restores registry values for every user profile, services, scheduled tasks, boot settings, power plans and power mode, the page file, hibernation, memory features and network settings, then verifies the result. AppX packages removed by Optimize Debloat (Copilot, Bing Search, Widgets) are reinstalled through WinGet when the PC is online.

**Undo cannot reverse:** files deleted by Cleanup, apps upgraded by WinGet, or DISM component cleanup.

TBOK also creates a System Restore point before changes when Windows allows it. If System Restore is unavailable (for example, turned off by Group Policy), the run continues and the Undo package is the rollback method.

---

## Audit

Audit (menu 1 or `/AUDIT`) checks the PC without changing anything and reports each item as:

- **PASS** - already matches the TBOK target
- **CHANGE** - Optimize or Gaming would change it
- **REVIEW** - worth a look (for example, low disk space or many startup apps)
- **UNKNOWN** - the value couldn't be read

It also lists the eight startup apps using the most memory in high to low order. A short summary shows on screen; the log has every detail.

---

## How TBOK adapts to each PC

Settings are chosen per PC, so a setting is only written where it actually does something:

- **Hardware:** RAM size, SSD or HDD, desktop or laptop, virtual machine, neural processor (NPU)
- **Windows build:** Windows 10-only and Windows 11-only settings are applied only where they exist
- **Managed PCs:** domain- and Microsoft Entra ID-joined PCs keep their organization's telemetry, Delivery Optimization and Widgets policies
- **Microsoft Defender for Endpoint:** TBOK does not disable Defender services or real-time protection. On Windows 10 1809 and later, the Defender for Endpoint EDR service does not depend on DiagTrack, so disabling Windows telemetry does not stop endpoint detection and response. Domain- and Microsoft Entra ID-joined PCs keep their organization's telemetry settings. The Defender scan CPU limit applies only to scheduled and manual scans.
- **Windows Insider builds:** keep the diagnostic settings Insider builds need
- **Virtual machines:** skip power plan, power throttling and processor boost changes, which the host controls
- **Office:** Office telemetry settings are applied only for installed Office versions

---

## What it does

### Optimize - system

1. **Hibernation and Fast Startup:** turned off on desktops, kept on laptops for low battery save state
2. **Legacy F8 boot menu:** enabled only when BitLocker is off; skipped if BitLocker is on or unknown
3. **Virtual memory:** sets a fixed page-file size based on RAM, so Windows doesn't stall while growing it (occurrs on systems with low ram)
4. **Memory features:** configures SysMain, Prefetch, Application PreLaunch, memory compression and page combining for your RAM and drive type
5. **Services:**
   1. Disables a few unnecessary services
   2. Sets services that don't need to run at startup to start on demand
   3. Ensures required Windows services start automatically
   4. Sets less essential services to delayed start
   5. Will not re-enable a service that has been administratively disabled, with the exception of sysmain.
6. **System-wide registry:**
   1. Removes the multimedia network packet cap during media playback (raises throughput on fast connections; does not lower ping)
   2. Sets the server IRP stack size (only affects PCs that share files or printers)
   3. Improves system responsiveness (SystemResponsiveness 10)
   4. Resets the service shutdown wait to the Windows default of 5 seconds, undoing shorter values set by other tools that can cause data loss
   5. Enables long file paths (why is this not on by default, Microsoft?)
   6. Groups svchost processes based on installed RAM
   7. Stops hardware "companion software" from installing automatically
   8. Turns off the web view in Windows Search, returning classic search
   9. Turns off the Windows OOBE privacy prompt for new users
   10. Turns off WPBT execution without overwriting the firmware value
   11. Fixes the network data usage graph not working
   12. Limits Microsoft Defender scan CPU usage
   13. Turns off Windows Error Reporting
   14. Sets Storage Sense to clean temporary files
   15. Turns off various intrusive Microsoft Edge behaviors, including running in the background and startup boost, enables ram saving measures
   16. Turns off Recall and AI data analysis, and on Copilot+ PCs, Click to Do and the Settings agent (not on managed PCs; Microsoft 365 Copilot is not affected)
   17. Turns off Windows Widgets by policy (Windows 11, not on managed PCs)
   18. Enables detailed startup, shutdown, sign-in and sign-out messages, so you can see what Windows is doing (you can disable this in the tools menu)
7. **Telemetry** (skipped on managed PCs and Insider builds): sets the lowest diagnostic data level and turns off the DiagTrack service and listener. On Home and Pro, Windows applies its lowest level, Required. Telemetry changes do not touch Microsoft Defender for Endpoint or Defender Antivirus services. Endpoint Analytics, Update Compliance and Windows Update for Business reports still require diagnostic data; they are left untouched on managed PCs and may not work on a personal PC with telemetry disabled.
8. **Network:** restores TCP autotuning to Normal if it was restricted, and enables RSS on capable network adapters
9. **System drive:** runs Windows' optimization for the detected media type (TRIM for SSDs, defrag for HDDs)

### Optimize - bloat removal

1. Removes the consumer Copilot app for all users and blocks it from coming back (Microsoft 365 Copilot is not affected)
2. Removes Bing Search
3. Removes Widgets and the Windows Web Experience Pack, which run a full web browser in RAM even if you never open them
4. Turns off wasteful scheduled tasks that run without consent, including Office telemetry tasks

### Optimize - every user and the Default profile

This is what most optimization and debloat tools get wrong: they only change the current user, when Microsoft clearly made bloat and data collection per-user.

**Explorer and taskbar**
1. Preserves your File Explorer folder views (`/RESETEXPLORERVIEWS` opts in to resetting them)
2. Opens File Explorer to "This PC" - faster load time (can be changed from the tools menu).
3. Restores the full Classic right-click menu (Windows 11) (can alternate between context-menu from the tools menu)
4. Enables the taskbar "End Task" right-click option (can also be changed from the tools menu)
5. Hides the Task View button (same as Alt+Tab)
6. Sets the taskbar search box to icon only
7. Hides the Chat (Teams) button on Windows 11 before 23H2
8. Hides the People and Meet Now buttons on Windows 10
9. Allows pinning more apps to Start

**Performance**
1. Turns off apps running in the background after they're closed
2. Turns on Game Mode, which reduces background activity while gaming
3. Shortens the menu show delay and keyboard repeat delay
4. Turns off some resource-heavy visual effects and animations without going drastic.
5. Turns on Optimizations for windowed games (Windows 11 22H2+) and Variable refresh rate (Windows 10 1903+), keeping Auto HDR and other graphics preferences

**Ads and suggestions** (the OS is NOT a billboard, Microsoft)
1. Disable Web search in Start, Start menu ads and recommendations
2. Disable File Explorer search suggestions and sync provider ads
3. Disable "Finish setting up your device" and "get the most out of Windows" prompts
4. Disable Lock screen tips and ads, Settings ads, home screen ads, welcome experience
5. Disable Personalized ads and the advertising ID
6. Disable Automatic install of suggested apps, and of OEM and preinstalled apps (the LG monitor McAfee incident)
7. Disable Windows content delivery, tips, Timeline suggestions (Windows 10)
8. Disable Tailored experiences and feedback frequency
9. Disable Legacy Copilot taskbar settings (before Windows 11 24H2)

**Privacy and other**
1. Turns off Cross-device Resume (skip this if you use Phone Link)
2. Turns off Office logging, client telemetry, feedback and the Customer Experience Program (only for installed Office versions)

**Left unchanged on purpose**
1. StickyKeys and other accessibility settings (I wanted it gone but the community voted to keep it)
2. ssh-agent startup, for SSH and developer workflows
3. AutoEndTasks stays off unless you use `/ALLOWFORCECLOSE` or Tools 9

### Gaming 

Use after optimize for better 1% lows, less input lag and steadier frame timing:

1. Deletes a forced HPET boot setting so Windows can redetect its timer on the next restart
2. Turns on Hardware-accelerated GPU scheduling (used only if your GPU supports it)
3. Sets the documented multimedia scheduler (MMCSS) Games and Audio profiles for responsiveness
4. **Desktops:** turns on the Ultimate Performance power plan (keeping your display, sleep and lid settings), turns off power throttling, and sets processor boost to Aggressive at Guaranteed
5. **Laptops:** sets processor boost to Aggressive at Guaranteed when plugged in and Efficient Aggressive on battery. Switches a Windows built-in plan to Balanced and sets the plugged-in power mode to Best performance. Manufacturer and custom power plans are kept as-is because I do not have time to test how they differ and how they are affected.
6. **Virtual machines:** power changes are skipped

### BeardSweeper disk cleanup (Tools 2 or `/CLEANUP`)

More comprehensive than most cleanup tools:
- Windows temp files, logs, crash dumps, error reports, thumbnail and icon caches, Delivery Optimization and update caches
- Per-user temp files and browser caches for Chrome, Edge and Firefox
- Disk Cleanup and component-store cleanup
- Disk space before and after for comparison

Interactive runs also ask about Microsoft app caches (Teams, Outlook, OneDrive, Office), the Recycle Bin, GPU shader caches, a Windows Search index reset, iOS backups and previous Windows installations. Apps that aren't installed are skipped and reported as "not found". `/CLEANUP` skips all optional items by default to be safe.

### WinGet updates (Tools 3 or `/WINGET`)

Updates installed apps with WinGet, installing or repairing WinGet first if needed.

### Check for updates (Tools 1)

Checks GitHub for a newer stable TBOK release, verifies the download, and saves it next to your current copy. It never replaces or starts it automatically, and never runs at startup.

---

## Logs

Each run writes a log next to the script: `TBOKwinOptimizer-<computer>-<date>-<time>.log`. The console shows a summary; the log has the details, including every setting checked, its original value and the result.

When reporting an issue on GitHub, please attach the log.

---

## Known limitations

- EnableFeeds registry key may be blocked by Windows on some PCs. TBOK reports it and continues.
- AppX reinstall during Undo needs internet and Microsoft Store access and installs the latest version.
- Cleanup deletions, WinGet upgrades and DISM component cleanup cannot be undone.
- Laptops on a manufacturer or custom power plan keep that plan, so power mode isn't changed. The plugged-in power mode can only be set while plugged in, so plug it in.
- Telemetry level 0 takes effect on Enterprise and Education. Home and Pro apply their lowest supported level, Required. Disabling telemetry can stop Endpoint Analytics, Update Compliance and Windows Update for Business reports. Microsoft Defender for Endpoint does not depend on DiagTrack on Windows 10 1809 and later; TBOK leaves all Defender services and real-time protection unchanged.

---

MORE TO COME, but only after testing. I am not going to add anything that is a placebo or an unverified improvement in testing.


*Excluding Raphire's sysprep mode for default profile application.
**Effects vary by Windows build, hardware and workload. Review the code and test on representative devices before broad deployment; no optimizer can guarantee that every feature or application stays unaffected. Some operations depend on the Windows edition or hardware and may be skipped or fail, so review the log after each run. Some settings are tradeoffs or preferences, so potentially disruptive choices are opt-in through switches. Settings can still affect application behavior, accessibility, security tooling or performance on a particular device. Measure performance before and after rather than assuming a particular improvement. Changes can affect user workflows, and you can reverse them with Undo.
