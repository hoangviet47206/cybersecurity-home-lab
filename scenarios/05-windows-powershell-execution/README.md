# Kịch bản 05 — Phát hiện Encoded PowerShell & ScriptBlock Execution (Windows + Sysmon)

> [!NOTE]
> **Trạng thái:** 🛠️ Sẵn sàng thực hành (Ready to Lab) · **Nhóm 2: Sau xâm nhập (Post-Compromise)**

| Thuộc tính | Giá trị |
|---|---|
| **MITRE ATT&CK** | `T1059.001` (PowerShell) · `T1027` (Obfuscated Files or Information) |
| **Wazuh Custom Rules** | `100030` (Sysmon ID 1, Level 10) · `100031` (PowerShell ID 4104, Level 10) |
| **Nguồn log** | `Microsoft-Windows-Sysmon/Operational` (ID `1`) · `Microsoft-Windows-PowerShell/Operational` (ID `4104`) |
| **File cấu hình & luật** | [`enable-audit-logging.ps1`](../../configs/windows/enable-audit-logging.ps1) · [`ossec-agent-windows.xml`](../../configs/wazuh/ossec-agent-windows.xml) · [`windows_post_compromise.xml`](../../detection-rules/wazuh/windows_post_compromise.xml) |

---

## 1. Mục tiêu

Giả lập giai đoạn ngay sau khi máy trạm nhân viên (`WS01`) bị xâm nhập: kẻ tấn công thực thi payload **PowerShell mã hóa Base64 (`-enc`)** để che giấu lệnh thật và né bộ lọc cơ bản.

- Dùng **Sysmon Event ID 1** ghi nhận cây tiến trình (`ParentImage` → `powershell.exe`) cùng tham số dòng lệnh gốc.
- Dùng **PowerShell ScriptBlock Logging (Event ID 4104)** thu giữ nội dung **đã được giải mã** trước khi thực thi.
- Xây dựng luật phát hiện trên Wazuh (`100030`, `100031`) và kiểm chứng quá trình triage.

---

## 2. Chuẩn bị môi trường trên `WS01` (Windows 10)

1. Chạy [`configs/windows/enable-audit-logging.ps1`](../../configs/windows/enable-audit-logging.ps1) bằng PowerShell (Administrator) để bật Event `4688` và `4104`.
2. Cài Sysmon với cấu hình SwiftOnSecurity (`Sysmon64.exe -accepteula -i sysmonconfig-export.xml`).
3. Cài Wazuh Agent trên `WS01` kết nối về Wazuh Manager (`192.168.129.131`) và thêm khối [`ossec-agent-windows.xml`](../../configs/wazuh/ossec-agent-windows.xml).
4. Nạp [`windows_post_compromise.xml`](../../detection-rules/wazuh/windows_post_compromise.xml) lên Wazuh Manager và khởi động lại `wazuh-manager`.

---

## 3. Các bước mô phỏng & Kiểm chứng

### Bước 1 — Tạo và chạy lệnh PowerShell mã hóa Base64 trên `WS01`

```powershell
# Mã hóa một lệnh trinh sát vô hại thành Base64 (UTF-16LE)
$cmd = 'whoami; hostname; ipconfig'
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))

# Chạy qua tham số -EncodedCommand (mô phỏng hành vi tấn công T1059.001)
powershell.exe -NoProfile -WindowStyle Hidden -EncodedCommand $encoded
```

### Bước 2 — Xác minh cảnh báo trên Wazuh Dashboard

Lọc theo `rule.id: (100030 OR 100031)`:
- **Rule `100030` (Sysmon ID 1):** Kiểm tra `win.eventdata.parentImage`, `win.eventdata.image`, `win.eventdata.commandLine` (chứa `-EncodedCommand`).
- **Rule `100031` (Event ID 4104):** Kiểm tra `win.eventdata.scriptBlockText` hiển thị nội dung thực thi sau giải mã.

### Checklist bằng chứng cần chụp (lưu vào `screenshots/`)

- [ ] `01-ws01-encoded-powershell-run.png` — Terminal chạy lệnh PowerShell `-EncodedCommand` trên `WS01`.
- [ ] `02-wazuh-rule-100030-sysmon1.png` — Chi tiết cảnh báo Rule `100030` (Sysmon Event ID 1) trên Wazuh.
- [ ] `03-wazuh-rule-100031-scriptblock.png` — Chi tiết cảnh báo Rule `100031` (Event ID 4104) thấy rõ lệnh giải mã.

---

[← Kịch bản 03: Webshell & C2 Hunting (Linux)](../03-webshell-c2-hunting/README.md) · [Trang chủ](../../README.md) · [Kịch bản 06: Credential Access (LSASS & Kerberoasting) →](../06-windows-credential-access/README.md)
