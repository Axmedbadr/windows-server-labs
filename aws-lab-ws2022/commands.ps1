# AWS Lab - Windows Server 2022 : all commands in order
# Run each block by hand in PowerShell "Run as administrator" (or SSM Session Manager on DC01).
# No passwords are stored here: the script asks for them with Read-Host / Get-Credential.
# Replace 100.x.y.z with the Tailscale IP of DC01.

# ---------------------------------------------------------------- A. DC01: prep
Set-TimeZone -Id "E. Africa Standard Time"
Rename-Computer -NewName DC01 -Force
Restart-Computer -Force
hostname                                   # DC01

# ---------------------------------------------------------------- B. DC01: AD DS + horizon.local
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSForest -DomainName horizon.local -DomainNetbiosName HORIZON -InstallDns -Force   # asks for the DSRM password; restarts
Get-ADDomain | Format-Table DNSRoot, NetBIOSName                                           # horizon.local  HORIZON

# ---------------------------------------------------------------- C. Tailscale
# GUI: install Tailscale on DC01 and on Windows 11 (same account)
tailscale ip -4                            # on DC01: note 100.x.y.z
# GUI: Tailscale admin > DNS > Add nameserver > Custom > 100.x.y.z > Restrict to domain: horizon.local
# Windows 11 (admin):
Add-Content C:\Windows\System32\drivers\etc\hosts "`n100.x.y.z  dc01.horizon.local`n100.x.y.z  horizon.local"
Test-NetConnection dc01.horizon.local -Port 389     # TcpTestSucceeded : True

# ---------------------------------------------------------------- D. Windows 11 joins the domain
(Get-CimInstance Win32_OperatingSystem).Caption      # Microsoft Windows 11 Pro
Set-TimeZone -Id "E. Africa Standard Time"
Add-Computer -DomainName horizon.local -Credential HORIZON\Administrator -Restart
# DC01:
Get-ADComputer -Filter * | Format-Table Name, Enabled

# ---------------------------------------------------------------- E. Password policy + users (DC01)
Set-ADDefaultDomainPasswordPolicy -Identity horizon.local -ComplexityEnabled $false -MinPasswordLength 0 -MinPasswordAge 0
gpupdate /force
Get-ADDefaultDomainPasswordPolicy | Format-List ComplexityEnabled, MinPasswordLength, MinPasswordAge
$pw = Read-Host "Password for accountant" -AsSecureString
New-ADUser -Name accountant -SamAccountName accountant -UserPrincipalName accountant@horizon.local `
  -AccountPassword $pw -PasswordNeverExpires $true -Enabled $true
New-ADUser -Name marketer -SamAccountName marketer -UserPrincipalName marketer@horizon.local `
  -PasswordNotRequired $true -PasswordNeverExpires $true -Enabled $true
Get-ADUser -Filter * | Format-Table Name, Enabled

# ---------------------------------------------------------------- F. Sign-in tests
Add-ADGroupMember -Identity "Remote Desktop Users" -Members accountant
# GUI: Default Domain Controllers Policy > User Rights Assignment >
#      Allow log on through Remote Desktop Services > Add: Remote Desktop Users
gpupdate /force
whoami                                     # on DC01 as accountant  -> horizon\accountant
whoami                                     # on Windows 11 as marketer -> horizon\marketer

# ---------------------------------------------------------------- G. Account lockout (threshold 3)
New-ADFineGrainedPasswordPolicy -Name AccountantLockout -Precedence 1 -MinPasswordLength 0 `
  -ComplexityEnabled $false -LockoutThreshold 3 -LockoutDuration 00:30:00 -LockoutObservationWindow 00:30:00
Add-ADFineGrainedPasswordPolicySubject -Identity AccountantLockout -Subjects accountant
Get-ADFineGrainedPasswordPolicy AccountantLockout | Format-List Name, LockoutThreshold, AppliesTo
Get-ADUser accountant -Properties LockedOut | Format-Table Name, LockedOut    # True after 3 wrong passwords
Unlock-ADAccount accountant

# ---------------------------------------------------------------- H. Logon hours 7 AM - 2 PM
net user marketer /times:Su-Sa,7AM-2PM /domain
net user marketer /domain                  # Logon hours allowed

# ---------------------------------------------------------------- I. NTFS permissions
New-Item -ItemType Directory "C:\SWE Evening"
icacls "C:\SWE Evening" /grant "HORIZON\accountant:(OI)(CI)RX" "HORIZON\marketer:(OI)(CI)F"
icacls "C:\SWE Evening"

# ---------------------------------------------------------------- J. SMB share + Offline Files
New-Item -ItemType Directory "C:\SWEE Offline"
New-SmbShare -Name "EVE Offline" -Path "C:\SWEE Offline" -ChangeAccess "HORIZON\marketer" -CachingMode Programs
icacls "C:\SWEE Offline" /grant "HORIZON\marketer:(OI)(CI)M"
Get-SmbShare "EVE Offline" | Format-List Name, Path, CachingMode            # CachingMode : Programs
Get-SmbShareAccess "EVE Offline"
# Windows 11 (admin): enable Offline Files, then restart
Invoke-CimMethod -ClassName Win32_OfflineFilesCache -MethodName Enable -Arguments @{Enable = $true}
Restart-Computer
# As marketer: \\dc01.horizon.local\EVE Offline > test.txt
# Tailscale Disconnect > edit test.txt > Save > Tailscale Connect > Sync Center > Sync All

# ---------------------------------------------------------------- K. Clean-up
Remove-Computer -WorkgroupName WORKGROUP -Restart   # Windows 11 leaves the domain
# hosts: delete the two horizon.local lines (Notepad as administrator)
# AWS: EC2 > DC01 > Instance state > Stop / Terminate
