<#
.SYNOPSIS
    Shows read-only information about the currently logged-on user.

.DESCRIPTION
    Get-UserInfo reports who is signed in to this Windows session: the
    account name, computer and domain or workgroup context, profile
    folder path, the security groups present in the current logon
    token, and the last logon time for the local account when Windows
    makes it available.

    This is local, read-only information about the current session. It
    does not query or administer a directory service, and it does not
    change any account, group membership, or profile.

.PARAMETER IncludeGroups
    Include the list of security groups in the current logon token.
    The list can be long, so it is opt-in.

.PARAMETER AsJson
    Output the result as JSON instead of a formatted list.

.EXAMPLE
    .\Get-UserInfo.ps1

    Shows the current user, profile path, and last logon if available.

.EXAMPLE
    .\Get-UserInfo.ps1 -IncludeGroups

    Also lists the security groups in the current logon token.

.NOTES
    Author : Jay Doshi
    Target : Windows PowerShell 5.1 or PowerShell 7 on Windows.
    Safety : Read-only. No account or group is changed.
#>
[CmdletBinding()]
param(
    [switch]$IncludeGroups,

    [switch]$AsJson
)

if ($env:OS -ne 'Windows_NT') {
    Write-Warning 'Get-UserInfo is designed for Windows and cannot run on this operating system.'
    return
}

try {
    # WindowsIdentity describes the account behind this PowerShell
    # session, which is exactly who a helpdesk technician is helping.
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()

    # Last logon is only available for local accounts through the
    # local account cmdlets, and may be empty. Treat it as best effort
    # rather than failing the whole report.
    $lastLogon = $null
    try {
        if (Get-Command -Name Get-LocalUser -ErrorAction SilentlyContinue) {
            $localUser = Get-LocalUser -Name $env:USERNAME -ErrorAction Stop
            $lastLogon = $localUser.LastLogon
        }
    }
    catch {
        Write-Verbose "Last logon time was not available: $($_.Exception.Message)"
    }

    # An ordered hashtable lets the optional Groups entry be included
    # in the same object without modifying it after creation.
    $properties = [ordered]@{
        UserName      = $identity.Name
        ComputerName  = $env:COMPUTERNAME
        UserDomain    = $env:USERDOMAIN
        ProfilePath   = $env:USERPROFILE
        HomeDrive     = $env:HOMEDRIVE
        LastLogon     = $lastLogon
        IsAdministrator = ([System.Security.Principal.WindowsPrincipal]$identity).IsInRole(
            [System.Security.Principal.WindowsBuiltInRole]::Administrator)
    }

    if ($IncludeGroups) {
        # Group SIDs in the token are translated to readable names.
        # A few built-in SIDs cannot always be translated; those are
        # shown as their SID instead of causing an error.
        $groupNames = foreach ($group in $identity.Groups) {
            try {
                $group.Translate([System.Security.Principal.NTAccount]).Value
            }
            catch {
                $group.Value
            }
        }

        $properties['Groups'] = @($groupNames | Sort-Object)
    }

    $result = [PSCustomObject]$properties

    if ($AsJson) {
        $result | ConvertTo-Json -Depth 3
    }
    else {
        $result | Format-List
    }
}
catch {
    Write-Warning "Could not read user information: $($_.Exception.Message)"
}
