<#
.SYNOPSIS
    Reports free space on local volumes and flags volumes running low.

.DESCRIPTION
    Get-DiskHealth lists each local volume that has a drive letter, its
    total size, free space, and percentage free. A volume is marked as
    "Warning" when its free space falls below the threshold, which is a
    common early check for slowdowns, failed updates, and application
    errors on a helpdesk call.

    The script only reads volume information. It does not delete files,
    change partitions, or alter any disk setting.

.PARAMETER ThresholdPercent
    Free-space percentage below which a volume is flagged as "Warning".
    The default is 15 percent.

.PARAMETER AsJson
    Output the result as JSON instead of a formatted table.

.EXAMPLE
    .\Get-DiskHealth.ps1

    Lists volumes and flags any with less than 15 percent free space.

.EXAMPLE
    .\Get-DiskHealth.ps1 -ThresholdPercent 20

    Uses a stricter 20 percent warning threshold.

.NOTES
    Author : Jay Doshi
    Target : Windows PowerShell 5.1 or PowerShell 7 on Windows.
    Safety : Read-only. No files or disk settings are changed.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 99)]
    [int]$ThresholdPercent = 15,

    [switch]$AsJson
)

if ($env:OS -ne 'Windows_NT') {
    Write-Warning 'Get-DiskHealth is designed for Windows and cannot run on this operating system.'
    return
}

try {
    # DriveType 3 means a local fixed disk. Network and removable drives
    # are excluded so the report focuses on the machine itself.
    $volumes = Get-CimInstance -ClassName Win32_LogicalDisk `
        -Filter 'DriveType = 3' -ErrorAction Stop |
        Where-Object { $_.DeviceID -and $_.Size -gt 0 }

    if (-not $volumes) {
        Write-Warning 'No local fixed volumes were found.'
        return
    }

    $report = foreach ($volume in $volumes) {
        $freePercent = [math]::Round(($volume.FreeSpace / $volume.Size) * 100, 1)

        $status = 'OK'
        if ($freePercent -lt $ThresholdPercent) {
            $status = 'Warning'
        }

        [PSCustomObject]@{
            Drive       = $volume.DeviceID
            Label       = $volume.VolumeName
            FileSystem  = $volume.FileSystem
            SizeGB      = [math]::Round($volume.Size / 1GB, 2)
            FreeGB      = [math]::Round($volume.FreeSpace / 1GB, 2)
            FreePercent = $freePercent
            Status      = $status
        }
    }

    if ($AsJson) {
        $report | ConvertTo-Json
    }
    else {
        $report | Format-Table -AutoSize

        # Repeat low-space volumes as warnings so they are hard to miss
        # when the output is pasted into a support ticket.
        foreach ($item in $report) {
            if ($item.Status -eq 'Warning') {
                Write-Warning "Drive $($item.Drive) has only $($item.FreePercent)% free space ($($item.FreeGB) GB of $($item.SizeGB) GB)."
            }
        }
    }
}
catch {
    Write-Warning "Could not read disk information: $($_.Exception.Message)"
}
