# AWS Lab - Windows Server 2022

A Windows Server 2022 domain controller on AWS EC2, with my own Windows 11 Pro laptop joined to the domain as the client.
Domain controller Windows Server 2022 ah oo ku yaal AWS EC2, iyo laptop-kayga Windows 11 Pro oo domain-ka ku biiray (client).

## Architecture / Qaab-dhismeedka

```
 Windows 11 Pro (laptop)  ──── RDP (3389, My IP only) ────►  AWS EC2: DC01
        │                                                    Windows Server 2022
        └──── Tailscale VPN (DNS: horizon.local) ─────────►  AD DS + DNS
                                                             domain: horizon.local
```

| Item | Value |
|------|-------|
| Cloud | AWS EC2, region eu-north-1 (Stockholm), Free Tier eligible instance |
| Server | Windows Server 2022 Base, 30 GiB gp3, hostname `DC01` |
| Domain | `horizon.local` (NetBIOS `HORIZON`) |
| Client | Windows 11 Pro |
| Access | RDP limited to my IP, SSM Session Manager, Tailscale |

## What I did / Waxa aan sameeyay

1. **EC2:** launched `DC01` (Windows Server 2022) with a security group that only allows RDP from my IP.
2. **Prep:** set the time zone and renamed the server to `DC01`.
3. **AD DS:** installed the role and promoted the server to the first domain controller of a new forest `horizon.local`.
4. **Client:** connected my Windows 11 Pro laptop through Tailscale and joined it to the domain.
5. **Users:** created domain users and tested sign-in on the server and on the client.
6. **Security:** a fine-grained password policy with account lockout, and logon-hour restrictions.
7. **File services:** NTFS permissions (read-only vs full control) and an SMB share with Offline Files caching, tested offline.

All commands are in [`commands.ps1`](commands.ps1). Screenshots are in [`screenshots/`](screenshots/).

## Screenshots

### 1. AWS EC2

| AMI: Windows Server 2022 Base | Security group: RDP from My IP only |
|---|---|
| ![AMI](screenshots/01-ec2-launch-ami.png) | ![Security group](screenshots/02-security-group-rdp-my-ip.png) |

| DC01 running | SSM Session Manager |
|---|---|
| ![DC01 running](screenshots/03-ec2-dc01-running.png) | ![Session Manager](screenshots/04-session-manager.png) |

### 2. Server prep and client

| Time zone + rename | `hostname` = DC01 after restart |
|---|---|
| ![Time zone and rename](screenshots/05-timezone-rename.png) | ![hostname](screenshots/06-hostname-dc01.png) |

| Client: Windows 11 Pro |
|---|
| ![Windows 11](screenshots/07-windows11-client.png) |

### 3. Active Directory Domain Services

| AD DS role installed | New forest: horizon.local |
|---|---|
| ![AD DS installed](screenshots/08-adds-role-installed.png) | ![New forest](screenshots/09-new-forest-horizon-local.png) |

| NetBIOS: HORIZON | All prerequisite checks passed |
|---|---|
| ![NetBIOS](screenshots/10-netbios-horizon.png) | ![Prerequisites](screenshots/11-prerequisites-passed.png) |

| Server Manager: AD DS + DNS |
|---|
| ![Server Manager](screenshots/12-server-manager-adds-dns.png) |

> IP addresses, the AWS account and console URL are blurred.

## Videos

Channel: [youtube.com/@AfricaTechLab](https://www.youtube.com/@AfricaTechLab)

- Qaybta 1: EC2, RDP, AD DS: *(dhowaan / coming soon)*
- Qaybta 2: users, lockout, logon hours, shares: *(dhowaan / coming soon)*

## Lessons learned / Casharrada

- `(Get-ComputerInfo).WindowsProductName` can say "Windows 10" on Windows 11. Use `(Get-CimInstance Win32_OperatingSystem).Caption` instead.
- A new forest shows a "DNS delegation" warning. That is normal when there is no parent zone.
- After promotion, sign in as `HORIZON\Administrator`. The first sign-in waits for the Group Policy Client.
- The public IP changes after Stop/Start. Stop the instance when you are not using it, so you are not charged.

## Clean-up

- Windows 11: leave the domain, then remove the `horizon.local` lines from the hosts file.
- AWS: stop or terminate `DC01`.
