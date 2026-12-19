<#
.SYNOPSIS
    Shows read-only network adapter, IP, gateway, and DNS information.

.DESCRIPTION
    Get-NetworkInfo summarises the local network configuration that a
    helpdesk technician usually asks for first: each adapter and its
    status, IPv4 address, default gateway, and DNS servers. It is a
    readable alternative to scanning raw ipconfig output during a call.

    The script only reads configuration. It does not change adapter
    settings, IP addresses, routes, or DNS configuration, and it does
    not send any network traffic.

.PARAMETER IncludeDisconnected
    Include adapters that are currently disconnected or disabled.
    By default only adapters that are up are shown.

.PARAMETER AsJson
    Output the result as JSON instead of a formatted table.

.EXAMPLE
    .\Get-NetworkInfo.ps1

    Shows adapters that are up, with IP, gateway, and DNS details.

.EXAMPLE
    .\Get-NetworkInfo.ps1 -IncludeDisconnected

    Shows every adapter, including disconnected ones.

.NOTES
    Author : Jay Doshi
    Target : Windows PowerShell 5.1 or PowerShell 7 on Windows.
    Safety : Read-only. Network configuration is never changed.
#>
[CmdletBinding()]
param(
    [switch]$IncludeDisconnected,

    [switch]$AsJson
)

if ($env:OS -ne 'Windows_NT') {
    Write-Warning 'Get-NetworkInfo is designed for Windows and cannot run on this operating system.'
    return
}

try {
    $configurations = Get-NetIPConfiguration -ErrorAction Stop

    if (-not $IncludeDisconnected) {
        $configurations = $configurations |
            Where-Object { $_.NetAdapter.Status -eq 'Up' }
    }

    if (-not $configurations) {
        Write-Warning 'No matching network adapters were found. Try the IncludeDisconnected switch.'
        return
    }

    $report = foreach ($configuration in $configurations) {
        # DNS servers arrive grouped by address family; flatten them
        # into one readable list.
        $dnsServers = $configuration.DNSServer |
            ForEach-Object { $_.ServerAddresses } |
            Where-Object { $_ }

        [PSCustomObject]@{
            Adapter      = $configuration.InterfaceAlias
            Description  = $configuration.InterfaceDescription
            Status       = $configuration.NetAdapter.Status.ToString()
            IPv4Address  = ($configuration.IPv4Address.IPAddress -join ', ')
            Gateway      = ($configuration.IPv4DefaultGateway.NextHop -join ', ')
            DnsServers   = ($dnsServers -join ', ')
            MacAddress   = $configuration.NetAdapter.MacAddress
        }
    }

    if ($AsJson) {
        $report | ConvertTo-Json
    }
    else {
        $report | Format-Table -AutoSize
    }
}
catch {
    Write-Warning "Could not read network information: $($_.Exception.Message)"
}
