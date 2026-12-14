# -----------------------------------------------------------------------------
# enable-audit-logging.ps1
# Chạy bằng PowerShell (Administrator) trên DC01 (Windows Server) và WS01 (Windows 10)
# Mục đích: Bật đầy đủ telemetry Windows phục vụ Kịch bản 05, 06, 07
# -----------------------------------------------------------------------------

Write-Host "[*] Bat Process Creation (Event 4688) kem Command Line..." -ForegroundColor Cyan
auditpol /set /subcategory:"Process Creation" /success:enable /failure:enable
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit" /v ProcessCreationIncludeCmdLine_Enabled /t REG_DWORD /d 1 /f

Write-Host "[*] Bat Kerberos Service Ticket (Event 4769 - Kerberoasting), Logon (4624/4625) & Scheduled Task (4698)..." -ForegroundColor Cyan
auditpol /set /subcategory:"Kerberos Service Ticket Operations" /success:enable /failure:enable
auditpol /set /subcategory:"Logon" /success:enable /failure:enable
auditpol /set /subcategory:"Other Object Access Events" /success:enable /failure:enable

Write-Host "[*] Bat PowerShell ScriptBlock Logging (Event 4104) & Module Logging (Event 4103)..." -ForegroundColor Cyan
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging" /v EnableScriptBlockLogging /t REG_DWORD /d 1 /f
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging" /v EnableModuleLogging /t REG_DWORD /d 1 /f
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames" /v "*" /t REG_SZ /d "*" /f

Write-Host "[+] Hoan tat! Kiem tra lai bang: auditpol /get /category:*" -ForegroundColor Green
