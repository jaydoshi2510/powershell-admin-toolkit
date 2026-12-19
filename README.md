# PowerShell Admin Toolkit

A small set of **read-only** PowerShell scripts for the first five minutes of a
Windows helpdesk call: What machine is this? How long has it been up? Is the
disk full? Is the service running? Who is signed in? What IP and DNS settings
does it have?

Built by **Jay Doshi** (Kitchener, Ontario) — IT support / application support.
Repository: <https://github.com/jaydoshi2510/powershell-admin-toolkit>

## The problem

On a support call, the same basic facts get asked again and again, and the
answers are scattered across Settings, Task Manager, `ipconfig`, and the
Services console. These scripts gather each set of facts in one command, in a
format that is easy to read aloud or paste into a support ticket. Every script
also supports `-AsJson`, so the output can be consumed by another tool instead
of read by a person.

## Scripts

| Script | What it reports | Example |
| --- | --- | --- |
| [`Get-SystemInfo.ps1`](scripts/Get-SystemInfo.ps1) | OS and build, uptime, processor, total/free RAM, logged-on user, manufacturer and model | `.\scripts\Get-SystemInfo.ps1` |
| [`Get-DiskHealth.ps1`](scripts/Get-DiskHealth.ps1) | Each local volume's size, free space and % free; flags volumes below a threshold (default 15%) | `.\scripts\Get-DiskHealth.ps1 -ThresholdPercent 20` |
| [`Get-ServiceStatus.ps1`](scripts/Get-ServiceStatus.ps1) | Status of named services, or (by default) automatic services that are not running | `.\scripts\Get-ServiceStatus.ps1 -Name Spooler, wuauserv` |
| [`Get-UserInfo.ps1`](scripts/Get-UserInfo.ps1) | Current user, profile path, administrator status, last logon if available, optional security groups in the logon token | `.\scripts\Get-UserInfo.ps1 -IncludeGroups` |
| [`Get-NetworkInfo.ps1`](scripts/Get-NetworkInfo.ps1) | Adapters, status, IPv4 address, default gateway, DNS servers, MAC address | `.\scripts\Get-NetworkInfo.ps1 -IncludeDisconnected` |

Each script has full comment-based help, so `Get-Help .\scripts\Get-SystemInfo.ps1 -Examples`
works the way a PowerShell user would expect.

## Requirements

- Windows 10/11 or Windows Server
- Windows PowerShell 5.1 (built into Windows) **or** PowerShell 7 on Windows
- No administrator rights needed for normal use, and no modules to install —
  the scripts use only built-in cmdlets (`Get-CimInstance`, `Get-Service`,
  `Get-NetIPConfiguration`, `Get-LocalUser` where available)

**Cross-platform note:** these scripts target Windows. They rely on Windows-only
CIM classes and cmdlets, so they do not run on macOS or Linux, even under
PowerShell 7. Each script checks the operating system first and exits with a
clear warning instead of a confusing error. Making the system/disk scripts
cross-platform is listed under future improvements.

If your execution policy blocks local scripts, run a single script without
changing the machine-wide policy:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Get-SystemInfo.ps1
```

## Usage and example output

The output below is **illustrative example output in the format these scripts
produce on Windows** — it was written by hand for this README, not captured
from a live machine (see [Testing](#testing) for why).

```powershell
PS C:\> .\scripts\Get-SystemInfo.ps1

ComputerName      : DESKTOP-EXAMPLE
LoggedOnUser      : DESKTOP-EXAMPLE\jdoe
OperatingSystem   : Microsoft Windows 11 Pro
OSVersion         : 10.0.22631
OSBuild           : 22631
Architecture      : 64-bit
LastBootTime      : 2026-12-15 8:04:12 AM
Uptime            : 4 days, 3 hours, 12 minutes
Processor         : Intel(R) Core(TM) i5-1135G7 @ 2.40GHz
LogicalProcessors : 8
TotalMemoryGB     : 15.73
FreeMemoryGB      : 6.42
Manufacturer      : Dell Inc.
Model             : Latitude 5420
```

```powershell
PS C:\> .\scripts\Get-DiskHealth.ps1

Drive Label FileSystem SizeGB FreeGB FreePercent Status
----- ----- ---------- ------ ------ ----------- ------
C:    OS    NTFS       237.87  21.4         9.0 Warning
D:    Data  NTFS       465.76 310.25        66.6 OK

WARNING: Drive C: has only 9% free space (21.4 GB of 237.87 GB).
```

```powershell
PS C:\> .\scripts\Get-ServiceStatus.ps1 -Name Spooler, wuauserv

Name     DisplayName    Status  StartType
----     -----------    ------  ---------
Spooler  Print Spooler  Running Automatic
wuauserv Windows Update Stopped Manual
```

```powershell
PS C:\> .\scripts\Get-NetworkInfo.ps1

Adapter Description              Status IPv4Address   Gateway     DnsServers           MacAddress
------- -----------              ------ -----------   -------     ----------           ----------
Wi-Fi   Intel(R) Wi-Fi 6 AX201   Up     192.168.1.42  192.168.1.1 192.168.1.1, 8.8.8.8 AA-BB-CC-DD-EE-FF
```

## Safety: read-only by design

These scripts are safe to run on a user's machine during a support call:

- They only **read** information — CIM queries, `Get-Service`,
  `Get-NetIPConfiguration`, and the current Windows identity.
- They contain **no state-changing cmdlets at all**: nothing that creates,
  deletes, modifies, starts, or stops anything. This is enforced by an
  automated check (see below), not just by intention.
- They send no network traffic, write no files, and need no elevation.
- Failures are reported as warnings with a plain-language message instead of
  raw stack traces, and best-effort fields (for example, last logon time for
  non-local accounts) degrade gracefully rather than failing the whole report.

One privacy note: the output includes the computer name, user name, profile
path, and IP/MAC addresses. That is exactly what a technician needs, but treat
pasted output in tickets accordingly.

## Testing

Honesty about how this was verified: the scripts were written in a Linux
environment where **PowerShell (`pwsh`) was not available**, so they have not
been executed end-to-end here. What was run is a static check suite,
[`tests/Test-Scripts.py`](tests/Test-Scripts.py), which verifies for every
script that it:

- has comment-based help (`.SYNOPSIS`, `.DESCRIPTION`, `.EXAMPLE`),
- declares `[CmdletBinding()]` and a `param` block,
- contains `try`/`catch` error handling,
- contains **no state-changing cmdlets** (a deny-list of verbs such as
  `Remove-`, `Stop-`, `Set-`, `New-`, `Restart-`, `Disable-`, checked even in
  comments so the read-only promise stays easy to audit),
- has balanced braces, parentheses, and brackets,
- contains nothing that looks like a hard-coded secret.

Run it with:

```bash
python3 tests/Test-Scripts.py
```

Result at time of writing: **all 5 scripts pass**. The checker itself was also
verified with a negative test — deliberately adding a destructive cmdlet to a
copy of a script makes the suite fail, as intended.

Static checks catch structural and safety problems; they are not a substitute
for running the scripts on Windows. The first thing to do on a Windows machine
is run each script once, plus `Get-Help` on each, and confirm the output
matches the examples above.

## What this demonstrates

- PowerShell fundamentals applied to real helpdesk questions: comment-based
  help, `[CmdletBinding()]`, typed and validated parameters, pipeline-friendly
  `[PSCustomObject]` output, and `-AsJson` for automation.
- Defensive scripting: OS checks, `try`/`catch` with readable warnings,
  best-effort fields that do not sink the whole report, and a hard read-only
  boundary suitable for running on an end user's machine.
- Working with Windows management data through CIM (`Win32_OperatingSystem`,
  `Win32_LogicalDisk`, `Win32_Service`) and built-in networking cmdlets.
- Honest scope: this is local-machine diagnostics. It does **not** administer
  a directory or device-management platform, and it makes no claim to
  hands-on Active Directory or Intune expertise — those are areas I am
  building toward, alongside my Microsoft 365 and Azure experience.

## Future improvements

- Run the scripts on Windows and capture real sample output for this README.
- Add Pester tests that run on a Windows CI runner, mocking the CIM and
  networking cmdlets so the formatting and threshold logic are unit-tested.
- Add a combined `Get-SupportSnapshot.ps1` that runs all five checks and
  writes one timestamped report a user could attach to a ticket.
- Cross-platform versions of the system and disk checks for PowerShell 7 on
  macOS/Linux, where the underlying data sources differ.
- Optional `-ComputerName` support for checking another machine on the local
  network, with the same read-only guarantee.

## License

[MIT](LICENSE) © 2026 Jay Doshi
