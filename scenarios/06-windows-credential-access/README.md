# Kịch bản 06 — Phát hiện Đánh cắp Thông tin Xác thực (LSASS Dump & Kerberoasting)

> [!NOTE]
> **Trạng thái:** 🛠️ Sẵn sàng thực hành (Ready to Lab) · **Nhóm 2: Sau xâm nhập (Post-Compromise)**

| Thuộc tính | Giá trị |
|---|---|
| **MITRE ATT&CK** | `T1003.001` (OS Credential Dumping: LSASS Memory) · `T1558.003` (Steal or Forge Kerberos Tickets: Kerberoasting) |
| **Wazuh Custom Rules** | `100032` (Sysmon ID 10 vào `lsass.exe`, Level 12) · `100033` (Event ID 4769 RC4 `0x17`, Level 11) |
| **Nguồn log** | `WS01` Sysmon Event ID `10` (ProcessAccess) · `DC01` Security Event ID `4769` (Kerberos Service Ticket) |
| **File cấu hình & luật** | [`enable-audit-logging.ps1`](../../configs/windows/enable-audit-logging.ps1) · [`windows_post_compromise.xml`](../../detection-rules/wazuh/windows_post_compromise.xml) |

---

## 1. Mục tiêu

Sau khi có chỗ đứng trên `WS01` với quyền nhân viên thường, kẻ tấn công tìm cách leo thang đặc quyền trong Active Directory bằng hai kỹ thuật đánh cắp thông tin xác thực kinh điển:

1. **LSASS Memory Dumping (`T1003.001`):** Đọc bộ nhớ tiến trình `lsass.exe` trên `WS01` để trích xuất hash/credential đang lưu trong RAM.
2. **Kerberoasting (`T1558.003`):** Dùng tài khoản domain thường yêu cầu `DC01` cấp vé dịch vụ (TGS) cho tài khoản có SPN (ví dụ `svc_sql`) với chuẩn mã hóa yếu **RC4 (`0x17`)** để mang ra ngoài bẻ khóa offline.

Trọng tâm kỹ năng SOC ở kịch bản này là **False Positive Tuning**: loại trừ các tiến trình hợp lệ của Windows (`MsMpEng.exe`, `svchost.exe`, `csrss.exe`) khi giám sát `lsass.exe`.

---

## 2. Các bước mô phỏng & Kiểm chứng

### Phần A — Mô phỏng LSASS Dump trên `WS01` (`T1003.001`)

Sử dụng **ProcDump** (Microsoft Sysinternals) hoặc **Atomic Red Team** (chỉ thực hiện trong lab cô lập):

```powershell
# Mô phỏng dump bộ nhớ lsass.exe bằng Sysinternals procdump64.exe
.\procdump64.exe -accepteula -ma lsass.exe C:\Temp\lsass.dmp

# Xóa file dump ngay sau khi xác nhận alert để đảm bảo an toàn lab
Remove-Item C:\Temp\lsass.dmp -Force
```

**Kỳ vọng trên Wazuh:** Rule **`100032` (Level 12)** kích hoạt từ Sysmon Event ID `10`, hiển thị `sourceImage` (`procdump64.exe`), `targetImage` (`C:\Windows\System32\lsass.exe`) và `grantedAccess` (`0x1fffff` hoặc `0x1410`).

---

### Phần B — Mô phỏng Kerberoasting từ `WS01` / Kali sang `DC01` (`T1558.003`)

1. Trên `DC01`, tạo một tài khoản dịch vụ giả lập (`svc_sql`) và gán SPN:
   ```powershell
   setspn -A MSSQLSvc/dc01.corp.local:1433 corp\svc_sql
   ```
2. Từ `WS01` (hoặc Kali dùng `impacket-GetUserSPNs`), yêu cầu TGS ticket cho tài khoản có SPN:
   ```powershell
   # Cách 1 (PowerShell thuần trên WS01)
   Add-Type -AssemblyName System.IdentityModel
   New-Object System.IdentityModel.Tokens.KerberosRequestorSecurityToken -ArgumentList "MSSQLSvc/dc01.corp.local:1433"
   ```
   ```bash
   # Cách 2 (từ Kali Linux)
   impacket-GetUserSPNs corp.local/nhanvien01:Password123 -dc-ip <IP_DC01> -request
   ```

**Kỳ vọng trên Wazuh:** Rule **`100033` (Level 11)** kích hoạt từ log Security trên `DC01` (Event ID `4769`) với `ticketEncryptionType: 0x17` và `serviceName: svc_sql`.

---

### Checklist bằng chứng cần chụp (lưu vào `screenshots/`)

- [ ] `01-lsass-dump-simulation.png` — Thực thi mô phỏng truy cập `lsass.exe` trên `WS01`.
- [ ] `02-wazuh-rule-100032-lsass.png` — Chi tiết cảnh báo Rule `100032` (Sysmon ID 10 + trường `grantedAccess`).
- [ ] `03-kerberoasting-request.png` — Yêu cầu TGS ticket cho SPN `svc_sql`.
- [ ] `04-wazuh-rule-100033-kerberoasting.png` — Chi tiết cảnh báo Rule `100033` (Event ID 4769, mã hóa `0x17`).

---

[← Kịch bản 05: Encoded PowerShell](../05-windows-powershell-execution/README.md) · [Trang chủ](../../README.md) · [Kịch bản 07: Persistence & Lateral Movement →](../07-windows-persistence-lateral-movement/README.md)
