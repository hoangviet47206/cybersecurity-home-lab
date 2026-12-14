# Cybersecurity Home Lab — SIEM, NIDS, Detection Engineering & SOAR

![Focus](https://img.shields.io/badge/Role-Blue%20Team%20%2F%20SOC%20Analyst-0284c7?style=flat-square)
![SIEM](https://img.shields.io/badge/SIEM-Wazuh-0369a1?style=flat-square)
![NIDS](https://img.shields.io/badge/NIDS-Suricata-ea580c?style=flat-square)
![Endpoint](https://img.shields.io/badge/Endpoint-Linux%20%2B%20Windows%20AD%20%28Sysmon%29-1d4ed8?style=flat-square)
![Malware](https://img.shields.io/badge/Malware-YARA-dc2626?style=flat-square)
![SOAR](https://img.shields.io/badge/SOAR-Shuffle%20%2B%20Telegram-7c3aed?style=flat-square)
![Framework](https://img.shields.io/badge/Framework-MITRE%20ATT%26CK-0f172a?style=flat-square)

Phòng lab an ninh mạng thực chiến theo mô hình **Blue Team / SOC**, được chia thành **2 giai đoạn phòng thủ rõ rệt**:
1. **Tấn công vành đai & Xâm nhập ban đầu (Perimeter & Initial Access):** Phát hiện và ngăn chặn các đợt tấn công từ bên ngoài vào dịch vụ công khai (SSH Brute-Force, SOAR Auto/Manual Ban, SQL Injection).
2. **Sau xâm nhập & Điều tra nội bộ (Post-Compromise & Internal Intrusion):** Săn tìm, truy vết và cô lập khi kẻ tấn công **đã vào được máy nạn nhân** — từ Webshell/C2 trên Linux đến chuỗi xâm nhập Windows Active Directory (Encoded PowerShell, LSASS Dump, Kerberoasting, Persistence & Lateral Movement).

> [!NOTE]
> Toàn bộ kịch bản tấn công và kiểm thử được thực hiện trong mạng lab cô lập chỉ phục vụ mục đích học tập, nghiên cứu và nâng cao năng lực phòng thủ.

---

## 1. Kiến trúc tổng thể Lab

<p align="center">
  <img src="docs/architecture/lab-architecture.svg" width="100%" alt="Sơ đồ kiến trúc tổng thể Cybersecurity Home Lab">
</p>

### Hạ tầng & vai trò các nút

| Thành phần | Nền tảng | Địa chỉ IP / Cổng | Vai trò chính |
|---|---|---|---|
| **Attacker / C2** | Kali Linux | `192.168.129.128` (`:4444`) | Mô phỏng tấn công SSH Brute-Force (`Hydra`), upload Webshell, khai thác SQLi (`curl`), Kerberoasting và lắng nghe kết nối C2 |
| **Linux Target** | Ubuntu Server 24.04 | `192.168.129.129` (`ens34`) | Chạy OpenSSH (`:2222`), ứng dụng web Node.js (`:8000`), MySQL nội bộ, Suricata NIDS, Wazuh Agent (FIM), YARA, `tcpdump`, `iptables` |
| **Windows AD Zone** *(Mở rộng Post-Compromise)* | `DC01` (Win Server 2022) + `WS01` (Win 10) | Domain `corp.local` | Mô phỏng doanh nghiệp Windows Active Directory, cài **Sysmon**, **PowerShell ScriptBlock Logging** và **Wazuh Agent** đẩy log về SIEM |
| **SIEM Manager** | Wazuh Manager | `192.168.129.131` (`:1514`, `:55000`) | Thu thập & tương quan log đa nền tảng (Linux, Suricata `eve.json`, App `app.json`, Windows Security/Sysmon/PowerShell), Custom Rules, Active Response & REST API |
| **SOAR Stack** | Shuffle SOAR + Telegram Bot | Webhook + Bot API | Điều phối cảnh báo thời gian thực và chặn thủ công (Human-in-the-loop). *(Giai đoạn đầu thử nghiệm với n8n + ngrok, sau chuyển sang Shuffle)* |

---

## 2. Danh mục kịch bản thực chiến (2 Nhóm)

### Nhóm 1 — Tấn công vành đai & Xâm nhập ban đầu (Perimeter & Initial Access)

Các kịch bản mô phỏng kẻ tấn công ở bên ngoài tìm cách phá vỡ lớp bảo vệ dịch vụ công khai trước khi có chỗ đứng trong hệ thống.

| # | Kịch bản | Trọng tâm kỹ thuật | Rules & MITRE ATT&CK | Trạng thái | Tài liệu |
|---|---|---|---|---|---|
| **01** | **SSH Brute-Force Detection** | Phân tích log `sshd`, so sánh luật mặc định (`5760`) và thiết kế Custom Rule theo tần suất + IP nguồn | `100001` (L10) · `T1110.001` | ✅ Hoàn thành | [Chi tiết →](scenarios/01-ssh-bruteforce/README.md) |
| **02** | **SOAR: Auto-Ban & Manual Ban** | So sánh hai mô hình phản ứng: Wazuh Active Response (`firewall-drop`) và phê duyệt thủ công qua Shuffle + Telegram + Wazuh API | `100001` (L10) · Auto & Human-in-the-loop | ✅ Hoàn thành | [Chi tiết →](scenarios/02-auto-ban/README.md) |
| **04** | **SQLi & Suricata NIDS Correlation** | Khai thác SQLi trên `/lab/search`, đối chiếu Suricata NIDS (*Attempted*) với Application JSON Log (*Successful*), kiểm chứng Wireshark và vá bằng Parameterized Query (`?`) | `100020–100023` (L8–L12) · `SID 9000001–9000002` · `T1190` | ✅ Hoàn thành | [Chi tiết →](scenarios/04-sqli-suricata-detection/README.md) |

---

### Nhóm 2 — Sau xâm nhập & Điều tra nội bộ (Post-Compromise & Internal Intrusion)

Các kịch bản giả định kẻ tấn công **đã vượt qua vành đai và có chỗ đứng trên máy nạn nhân**, tập trung vào phát hiện hành vi sau xâm nhập trên cả **Linux** và **Windows Active Directory**.

| # | Kịch bản | Môi trường | Trọng tâm kỹ thuật | Rules & MITRE ATT&CK | Trạng thái | Tài liệu |
|---|---|---|---|---|---|---|
| **03** | **Webshell & C2 Hunting** | Linux (Ubuntu) | Wazuh FIM realtime kích hoạt YARA quét webshell đã tải lên, bắt gói tin C2 bằng `tcpdump`/Wireshark, trích IOC và cô lập `iptables` + quarantine | `100005` (L12) · `T1505.003` | ✅ Hoàn thành | [Chi tiết →](scenarios/03-webshell-c2-hunting/README.md) |
| **05** | **Encoded PowerShell Execution** | Windows 10 (`WS01`) | Phát hiện lệnh PowerShell mã hóa Base64 (`-enc`) bằng **Sysmon ID 1** và giải mã nội dung thực thi qua **PowerShell Event ID 4104** | `100030–100031` (L10) · `T1059.001` | 🛠️ Sẵn sàng lab | [Chi tiết →](scenarios/05-windows-powershell-execution/README.md) |
| **06** | **Credential Access: LSASS & Kerberoasting** | Windows AD (`WS01` → `DC01`) | Phát hiện đọc bộ nhớ `lsass.exe` (**Sysmon ID 10** + tuning loại trừ tiến trình sạch) và Kerberoasting RC4 `0x17` (**Event ID 4769**) | `100032–100033` (L11–L12) · `T1003.001`, `T1558.003` | 🛠️ Sẵn sàng lab | [Chi tiết →](scenarios/06-windows-credential-access/README.md) |
| **07** | **Persistence, Lateral Movement & DFIR** | Windows AD (`WS01` → `DC01`) | Phát hiện Scheduled Task (`4698`), Registry Run Key (**Sysmon ID 13**), di chuyển ngang PsExec (`4624` + `7045`) và điều tra/cô lập endpoint | `100034–100036` (L9–L12) · `T1053.005`, `T1547.001`, `T1021.002` | 🛠️ Sẵn sàng lab | [Chi tiết →](scenarios/07-windows-persistence-lateral-movement/README.md) |

---

## 3. Detection Engineering (v1 Lab-Tested vs v2 Hardened)

Toàn bộ rule phát hiện được tập trung tại [`detection-rules/`](detection-rules/README.md) và phân loại rõ trạng thái kiểm chứng:

- **v1 (Lab-Tested — Kịch bản 01–04):** Phiên bản đã triển khai thực tế trong lab và khớp 100% với ảnh chụp minh chứng.
- **v2 (Hardened — chưa kiểm thử lại):** Phiên bản cải tiến sau khi đánh giá giới hạn của v1 (giảm false positive cho YARA, tách trường `yara_rule`/`yara_file` trong decoder, chống bypass cho Suricata/Wazuh SQLi, thêm Rule `100002` phát hiện SSH brute-force thành công).
- **Windows Post-Compromise (`windows_post_compromise.xml` — Kịch bản 05–07):** Bộ rule `100030–100036` đã chuẩn bị sẵn cho Sysmon, PowerShell `4104` và Active Directory Security/System logs.

---

## 4. Tài liệu, Cấu hình & Bằng chứng (Artifacts & Evidence)

| Danh mục | Tệp tin | Mô tả |
|---|---|---|
| **Tài liệu thuyết minh** | [`Document_VI.pdf`](docs/Document_VI.pdf) · [`Document_EN.pdf`](docs/Document_EN.pdf) | Tài liệu tổng quan và hướng dẫn chi tiết dự án (Tiếng Việt & Tiếng Anh) |
| **Báo cáo kỹ thuật** | [`baseline-report.pdf`](reports/final-report/baseline-report.pdf) · [`baseline-progress-report.docx`](reports/technical-report/baseline-progress-report.docx) | Báo cáo tổng kết và tiến độ triển khai hệ thống lab |
| **Bộ luật phát hiện** | [`detection-rules/README.md`](detection-rules/README.md) | Bảng tổng hợp toàn bộ Wazuh XML (Linux & Windows AD), Suricata rules và YARA rules |
| **Active Response Script** | [`yara_scanner.sh`](scripts/wazuh/yara_scanner.sh) | Script Bash nhận JSON từ Wazuh FIM, gọi YARA quét tệp mới và ghi log kích hoạt Rule `100005` |
| **Cấu hình Wazuh (Linux)** | [`ossec.conf`](configs/wazuh/ossec.conf) · [`ossec-agent-scenario04.xml`](configs/wazuh/ossec-agent-scenario04.xml) · [`manager-ossec-template.xml`](configs/wazuh/manager-ossec-template.xml) | Cấu hình Wazuh Agent Ubuntu và mẫu cấu hình Manager (Active Response, Integration) |
| **Cấu hình Windows / AD** | [`enable-audit-logging.ps1`](configs/windows/enable-audit-logging.ps1) · [`ossec-agent-windows.xml`](configs/wazuh/ossec-agent-windows.xml) | Script bật Audit Policy + PowerShell 4104 và cấu hình Wazuh Agent Windows thu thập Sysmon/Event Logs |
| **Bằng chứng điều tra** | [`c2_traffic.pcap`](evidence/03-webshell-c2-hunting/c2_traffic.pcap) · [`malware_hash.txt`](evidence/03-webshell-c2-hunting/malware_hash.txt) | Gói tin C2 (`192.168.129.128:4444`) và mã băm MD5/SHA-256 của mẫu `victory_webshell.js` |
| **Ứng dụng mục tiêu** | [`targets/employee-management`](targets/employee-management/Readme.md) | Ứng dụng web Node.js/Express + MySQL dùng làm đối tượng giám sát trong lab |

---

## 5. Cấu trúc kho lưu trữ

```text
cybersecurity-home-lab/
├── configs/
│   ├── wazuh/                                  # Cấu hình Wazuh Agent (Linux/Windows) & mẫu Manager
│   └── windows/                                # Script bật Windows Audit Policy & PowerShell Logging
├── detection-rules/                            # Bộ luật tập trung (Wazuh Linux/Windows, Suricata, YARA)
├── docs/                                       # Tài liệu dự án (VI/EN) & sơ đồ kiến trúc tổng thể
├── evidence/03-webshell-c2-hunting/            # Chứng cứ điều tra số (PCAP, MD5/SHA-256 hash)
├── reports/                                    # Báo cáo tiến độ & báo cáo tổng kết (PDF/DOCX)
├── scenarios/
│   ├── 01-ssh-bruteforce/                      # [Nhóm 1 - Perimeter] SSH Brute-Force Detection
│   ├── 02-auto-ban/                            # [Nhóm 1 - Perimeter] SOAR Auto-Ban & Manual Ban
│   ├── 03-webshell-c2-hunting/                 # [Nhóm 2 - Post-Compromise] Webshell & C2 Hunting (Linux)
│   ├── 04-sqli-suricata-detection/             # [Nhóm 1 - Perimeter] SQLi, Suricata NIDS & Remediation
│   ├── 05-windows-powershell-execution/        # [Nhóm 2 - Post-Compromise] Encoded PowerShell (Windows)
│   ├── 06-windows-credential-access/           # [Nhóm 2 - Post-Compromise] LSASS Dump & Kerberoasting (AD)
│   └── 07-windows-persistence-lateral-movement/# [Nhóm 2 - Post-Compromise] Persistence & Lateral Movement (AD)
├── scripts/wazuh/                              # Script Active Response (yara_scanner.sh)
└── targets/employee-management/                # Ứng dụng web mục tiêu (Node.js / Express / MySQL)
```

---

## 6. Kỹ năng & Công nghệ áp dụng

- **SIEM & Multi-OS Log Engineering:** Wazuh Manager/Agent (Linux & Windows), Sysmon, PowerShell ScriptBlock Logging (`4104`), Windows Security/AD Event Logs (`4624`, `4698`, `4769`, `7045`), FIM, Custom Decoders & Rules, MITRE ATT&CK Mapping.
- **NIDS & AppSec Remediation:** Suricata NIDS (Custom Rules, `eve.json`), đối chiếu *Attempted* vs *Successful* qua Application JSON Log, vá SQL Injection bằng Parameterized Query (`?`).
- **Malware & Network Forensics:** YARA rule authoring, `tcpdump`, Wireshark (Follow TCP/HTTP Stream), trích xuất IOC (File Hash, IP/Port C2, HTTP payload).
- **SOAR & Incident Response:** Wazuh Active Response (`firewall-drop`), Shuffle SOAR / n8n workflow, Telegram Bot, Wazuh REST API, cô lập mạng `iptables`, Quarantine & Linux/Windows hardening.
