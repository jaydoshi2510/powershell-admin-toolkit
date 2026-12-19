<#
.SYNOPSIS
    Shows a read-only summary of the local Windows computer.

.DESCRIPTION
    Get-SystemInfo collects basic diagnostic information that is useful at
    the start of a helpdesk call: computer name, operating system and build,
    uptime since last boot, processor, installed and free memory, and the
    currently logged-on user.

    The script only reads information. It does not change any setting,
    service, user account, or file.

.PARAMETER AsJson
    Output the result as JSON instead of a formatted object. Useful when
    another tool or script needs to consume the output.

.EXAMPLE
    .\Get-SystemInfo.ps1

    Shows the system summary as a formatted list.

.EXAMPLE
    .\Get-SystemInfo.ps1 -AsJson

    Shows the same summary as JSON.

.NOTES
    Author : Jay Doshi
    Target : Windows PowerShell 5.1 or PowerShell 7 on Windows.
    Safety : Read-only. No system state is changed.
#>
[CmdletBinding()]
param(
    [switch]$AsJson
)

# These scripts target Windows. Fail with a clear message elsewhere
# instead of producing confusing errors from Windows-only cmdlets.
if ($env:OS -ne 'Windows_NT') {
    Write-Warning 'Get-SystemInfo is designed for Windows and cannot run on this operating system.'
    return
}

try {
    # CIM queries are read-only and work in both Windows PowerShell 5.1
    # and PowerShell 7 on Windows.
    $operatingSystem = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $computerSystem  = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    $processor       = Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop |
        Select-Object -First 1

    # Uptime is derived from the last boot time reported by Windows.
    $lastBoot = $operatingSystem.LastBootUpTime
    $uptime   = (Get-Date) - $lastBoot

    # Win32_OperatingSystem reports memory in kilobytes.
    $totalMemoryGB = [math]::Round($computerSystem.TotalPhysicalMemory / 1GB, 2)
    $freeMemoryGB  = [math]::Round($operatingSystem.FreePhysicalMemory / 1MB, 2)

    $result = [PSCustomObject]@{
        ComputerName   = $env:COMPUTERNAME
        LoggedOnUser   = "$env:USERDOMAIN\$env:USERNAME"
        OperatingSystem = $operatingSystem.Caption
        OSVersion      = $operatingSystem.Version
        OSBuild        = $operatingSystem.BuildNumber
        Architecture   = $operatingSystem.OSArchitecture
        LastBootTime   = $lastBoot
        Uptime         = '{0} days, {1} hours, {2} minutes' -f $uptime.Days, $uptime.Hours, $uptime.Minutes
        Processor      = $processor.Name.Trim()
        LogicalProcessors = $computerSystem.NumberOfLogicalProcessors
        TotalMemoryGB  = $totalMemoryGB
        FreeMemoryGB   = $freeMemoryGB
        Manufacturer   = $computerSystem.Manufacturer
        Model          = $computerSystem.Model
    }

    if ($AsJson) {
        $result | ConvertTo-Json
    }
    else {
        $result | Format-List
    }
}
catch {
    Write-Warning "Could not read system information: $($_.Exception.Message)"
}
