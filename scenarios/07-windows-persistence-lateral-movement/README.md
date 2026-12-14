# Kịch bản 07 — Duy trì quyền (Persistence), Di chuyển ngang (Lateral Movement) & Điều tra DFIR

> [!NOTE]
> **Trạng thái:** 🛠️ Sẵn sàng thực hành (Ready to Lab) · **Nhóm 2: Sau xâm nhập (Post-Compromise)**

| Thuộc tính | Giá trị |
|---|---|
| **MITRE ATT&CK** | `T1053.005` (Scheduled Task) · `T1547.001` (Registry Run Keys) · `T1021.002` (SMB/Windows Admin Shares) |
| **Wazuh Custom Rules** | `100034` (Event 4698, Level 9) · `100035` (Sysmon 13, Level 10) · `100036` (Event 7045 PsExec, Level 12) |
| **Nguồn log** | `WS01` Security `4698` & Sysmon `13` · `DC01` Security `4624` (Logon Type 3) & System `7045` |
| **File cấu hình & luật** | [`enable-audit-logging.ps1`](../../configs/windows/enable-audit-logging.ps1) · [`windows_post_compromise.xml`](../../detection-rules/wazuh/windows_post_compromise.xml) |

---

## 1. Mục tiêu

Hoàn thiện chuỗi tấn công sau xâm nhập (Post-Compromise Kill Chain) trên môi trường Windows Active Directory:

1. **Persistence trên `WS01`:** Kẻ tấn công cài cơ chế tự khởi động bằng **Scheduled Task (`T1053.005`)** và **Registry Run Key (`T1547.001`)** để giữ quyền truy cập sau khi máy khởi động lại.
2. **Lateral Movement sang `DC01`:** Dùng tài khoản đặc quyền thu được từ [Kịch bản 06](../06-windows-credential-access/README.md) kết nối qua SMB/PsExec (`T1021.002`) sang máy chủ Domain Controller `DC01`.
3. **DFIR & Containment:** Đối chiếu chuỗi sự kiện trên Wazuh (`4698` → `Sysmon 13` → `4624` + `7045`), thu thập artifact điều tra (hoặc cô lập máy bằng Velociraptor / Windows Firewall) và dọn sạch persistence.

---

## 2. Các bước mô phỏng & Kiểm chứng

### Phần A — Mô phỏng Persistence trên `WS01`

```powershell
# 1. Tạo Scheduled Task (kích hoạt Event ID 4698 -> Wazuh Rule 100034)
schtasks /create /tn "LabPersistenceUpdate" /tr "cmd.exe /c whoami" /sc onlogon /f

# 2. Thêm Registry Run Key (kích hoạt Sysmon Event ID 13 -> Wazuh Rule 100035)
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "LabUpdater" /t REG_SZ /d "C:\Windows\System32\cmd.exe /c echo persistence" /f
```

### Phần B — Mô phỏng Lateral Movement sang `DC01` qua PsExec / SMB

```powershell
# Từ WS01 (hoặc dùng impacket-psexec từ Kali) thực thi lệnh từ xa trên DC01
.\PsExec64.exe \\DC01 -u corp\Administrator -p <Password> cmd.exe /c whoami
```

**Kỳ vọng trên Wazuh:**
- Trên `DC01`, Event ID **`4624` (Logon Type 3 — Network Logon)** xuất hiện ngay trước Event ID **`7045` (Service `PSEXESVC` installed)** → kích hoạt **Rule `100036` (Level 12)**.

### Phần C — Eradication & Containment

```powershell
# Dọn sạch persistence trên WS01
schtasks /delete /tn "LabPersistenceUpdate" /f
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "LabUpdater" /f
```

*(Tùy chọn nâng cao: dùng **Velociraptor** thu thập `Windows.Forensics.Prefetch`, `Windows.System.TaskScheduler`, `Windows.Sys.StartupItems` và bấm `Windows.Remediation.Quarantine` để cô lập `WS01`.)*

---

### Checklist bằng chứng cần chụp (lưu vào `screenshots/`)

- [ ] `01-ws01-persistence-creation.png` — Tạo Scheduled Task & Registry Run Key trên `WS01`.
- [ ] `02-wazuh-rules-100034-100035.png` — Cảnh báo Persistence trên Wazuh Dashboard.
- [ ] `03-psexec-lateral-movement.png` — Thực thi lệnh từ xa sang `DC01` bằng PsExec.
- [ ] `04-wazuh-rule-100036-psexec.png` — Cảnh báo Rule `100036` (Event 7045) kết hợp Event 4624 trên `DC01`.
- [ ] `05-containment-eradication.png` — Gỡ bỏ persistence / cô lập máy và xác nhận sạch.

---

[← Kịch bản 06: Credential Access](../06-windows-credential-access/README.md) · [Quay về trang chủ](../../README.md)
