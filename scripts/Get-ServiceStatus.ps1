<#
.SYNOPSIS
    Checks the status of Windows services without changing them.

.DESCRIPTION
    Get-ServiceStatus answers two common helpdesk questions:

    1. Is a named service running? Use the Name parameter, for example
       to check the Print Spooler or Windows Update service.
    2. Which services that are configured to start automatically are
       not currently running? Run the script with no parameters, or
       with the StoppedAutomaticOnly switch.

    The script only reads service state. It never starts, halts, or
    reconfigures a service.

.PARAMETER Name
    One or more service names to check, for example Spooler or wuauserv.
    Accepts the short service name, not the display name.

.PARAMETER StoppedAutomaticOnly
    List services configured for automatic startup that are not running.
    This is also the default behaviour when no name is supplied.

.PARAMETER AsJson
    Output the result as JSON instead of a formatted table.

.EXAMPLE
    .\Get-ServiceStatus.ps1

    Lists automatic services that are not currently running.

.EXAMPLE
    .\Get-ServiceStatus.ps1 -Name Spooler, wuauserv

    Checks the status of the Print Spooler and Windows Update services.

.NOTES
    Author : Jay Doshi
    Target : Windows PowerShell 5.1 or PowerShell 7 on Windows.
    Safety : Read-only. Service state is never changed.
#>
[CmdletBinding()]
param(
    [string[]]$Name,

    [switch]$StoppedAutomaticOnly,

    [switch]$AsJson
)

if ($env:OS -ne 'Windows_NT') {
    Write-Warning 'Get-ServiceStatus is designed for Windows and cannot run on this operating system.'
    return
}

try {
    $report = @()

    if ($Name) {
        # Named mode: report each requested service, and warn clearly
        # about any name that does not exist on this machine.
        foreach ($serviceName in $Name) {
            try {
                $service = Get-Service -Name $serviceName -ErrorAction Stop
                $report += [PSCustomObject]@{
                    Name        = $service.Name
                    DisplayName = $service.DisplayName
                    Status      = $service.Status.ToString()
                    StartType   = $service.StartType.ToString()
                }
            }
            catch {
                Write-Warning "Service '$serviceName' was not found on this computer."
            }
        }
    }
    else {
        # Default mode: automatic services that are not running can
        # point at a failed update, a broken application, or a
        # dependency problem worth investigating.
        $stoppedAutomatic = Get-CimInstance -ClassName Win32_Service `
            -Filter "StartMode = 'Auto' AND State <> 'Running'" `
            -ErrorAction Stop

        $report = foreach ($service in $stoppedAutomatic) {
            [PSCustomObject]@{
                Name        = $service.Name
                DisplayName = $service.DisplayName
                Status      = $service.State
                StartType   = $service.StartMode
            }
        }

        if (-not $report) {
            Write-Output 'All automatic services are currently running.'
            return
        }
    }

    if ($AsJson) {
        $report | ConvertTo-Json
    }
    else {
        $report | Sort-Object -Property Name | Format-Table -AutoSize
    }
}
catch {
    Write-Warning "Could not read service information: $($_.Exception.Message)"
}
