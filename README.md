# Cybersecurity Home Lab — SIEM, NIDS, Detection Engineering & SOAR

![Focus](https://img.shields.io/badge/Role-Blue%20Team%20%2F%20SOC%20Analyst-0284c7?style=flat-square)
![SIEM](https://img.shields.io/badge/SIEM-Wazuh-0369a1?style=flat-square)
![NIDS](https://img.shields.io/badge/NIDS-Suricata-ea580c?style=flat-square)
![Malware](https://img.shields.io/badge/Malware-YARA-dc2626?style=flat-square)
![SOAR](https://img.shields.io/badge/SOAR-Shuffle%20%2B%20Telegram-7c3aed?style=flat-square)
![Framework](https://img.shields.io/badge/Framework-MITRE%20ATT%26CK-0f172a?style=flat-square)

Phòng lab an ninh mạng thực chiến theo mô hình **Blue Team / SOC**, mô phỏng trọn vẹn vòng đời giám sát và ứng phó sự cố: **Thu thập telemetry đa nguồn** (Endpoint, Suricata NIDS, Application JSON Log) → **Detection Engineering** (Wazuh, Suricata, YARA) → **SOAR Automation** (Auto-Ban & Human-in-the-loop) → **Network Forensics** (`tcpdump`, Wireshark) → **Containment & Code Remediation**.

> [!NOTE]
> Toàn bộ kịch bản tấn công và kiểm thử được thực hiện trong mạng lab cô lập (`192.168.129.0/24`) chỉ phục vụ mục đích học tập, nghiên cứu và nâng cao năng lực phòng thủ.

---

## 1. Kiến trúc tổng thể Lab

<p align="center">
  <img src="docs/architecture/lab-architecture.svg" width="100%" alt="Sơ đồ kiến trúc tổng thể Cybersecurity Home Lab">
</p>

### Hạ tầng & vai trò các nút

| Thành phần | Nền tảng | Địa chỉ IP / Cổng | Vai trò chính |
|---|---|---|---|
| **Attacker / C2** | Kali Linux | `192.168.129.128` (`:4444`) | Mô phỏng tấn công SSH Brute-Force (`Hydra`), upload Webshell, khai thác SQLi (`curl`) và lắng nghe kết nối C2 |
| **Target Endpoint** | Ubuntu Server 24.04 | `192.168.129.129` (`ens34`) | Chạy OpenSSH (`:2222`), ứng dụng web Node.js (`:8000`), MySQL nội bộ, Suricata NIDS, Wazuh Agent (FIM), YARA, `tcpdump`, `iptables` |
| **SIEM Manager** | Wazuh Manager | `192.168.129.131` (`:1514`, `:55000`) | Thu thập & tương quan log (`auth.log`, FIM/YARA, `eve.json`, `app.json`), Custom Decoders/Rules, Active Response & REST API |
| **SOAR Stack** | Shuffle SOAR + Telegram Bot | Webhook + Bot API | Điều phối cảnh báo thời gian thực và chặn thủ công (Human-in-the-loop). *(Giai đoạn đầu thử nghiệm với n8n + ngrok, sau chuyển sang Shuffle)* |

---

## 2. Danh mục kịch bản thực chiến

| # | Kịch bản | Kỹ thuật phòng thủ trọng tâm | Rules & MITRE ATT&CK | Tài liệu |
|---|---|---|---|---|
| **01** | **SSH Brute-Force Detection** | Phân tích log `sshd`, so sánh luật mặc định (`5760`) và thiết kế Custom Rule theo tần suất + IP nguồn | `100001` (L10) · `T1110.001` | [Chi tiết →](scenarios/01-ssh-bruteforce/README.md) |
| **02** | **SOAR: Auto-Ban & Manual Ban** | So sánh hai mô hình phản ứng: Wazuh Active Response (`firewall-drop`) và phê duyệt thủ công qua Shuffle + Telegram + Wazuh API | `100001` (L10) · Auto & Human-in-the-loop | [Chi tiết →](scenarios/02-auto-ban/README.md) |
| **03** | **Webshell & C2 Hunting** | Wazuh FIM realtime kích hoạt YARA quét tệp mới, bắt gói tin C2 bằng `tcpdump`/Wireshark, trích IOC và cô lập `iptables` + quarantine | `100005` (L12) · `T1505.003` | [Chi tiết →](scenarios/03-webshell-c2-hunting/README.md) |
| **04** | **SQLi & Suricata NIDS Correlation** | Khai thác SQLi trên `/lab/search`, đối chiếu Suricata NIDS (*Attempted*) với Application JSON Log (*Successful*), kiểm chứng Wireshark và vá bằng Parameterized Query (`?`) | `100020–100023` (L8–L12) · `SID 9000001–9000002` · `T1190` | [Chi tiết →](scenarios/04-sqli-suricata-detection/README.md) |

---

## 3. Detection Engineering (v1 Lab-Tested vs v2 Hardened)

Toàn bộ rule phát hiện được tập trung tại [`detection-rules/`](detection-rules/README.md) và chia làm hai phiên bản để đảm bảo tính trung thực với bằng chứng đã chạy đồng thời thể hiện tư duy tinh chỉnh luật (rule tuning):

- **v1 (Lab-Tested):** Phiên bản đã triển khai thực tế trong lab và khớp 100% với ảnh chụp minh chứng.
- **v2 (Hardened — chưa kiểm thử lại):** Phiên bản cải tiến sau khi đánh giá giới hạn của v1:
  - **YARA (`webshell_detection_v2.yar`):** Thay `any of them` bằng điều kiện tổ hợp (`child_process` + hàm thực thi + đầu vào/mạng) để giảm false positive trên mã nguồn sạch.
  - **Wazuh Decoder (`webshell_detection_v2.xml`):** Tách trường `yara_rule` và `yara_file` phục vụ lọc dashboard và tự động cách ly.
  - **Suricata & Wazuh SQLi (`local-sqli-v2.rules`, `sqli_detection_v2.xml`):** Chống bypass (tautology dạng số, payload không khoảng trắng, POST body), yêu cầu `rows_returned > 0` cho Rule `100022` để tránh báo nhầm sau khi đã vá, thêm tương quan `100024` cho hành vi quét tự động.
  - **SSH (`ssh_bruteforce_v2.xml`):** Thêm Rule `100002` (Level 14) cảnh báo khi IP vừa brute-force lại đăng nhập thành công (`5715`).

---

## 4. Tài liệu, Cấu hình & Bằng chứng (Artifacts & Evidence)

| Danh mục | Tệp tin | Mô tả |
|---|---|---|
| **Tài liệu thuyết minh** | [`Document_VI.pdf`](docs/Document_VI.pdf) · [`Document_EN.pdf`](docs/Document_EN.pdf) | Tài liệu tổng quan và hướng dẫn chi tiết dự án (Tiếng Việt & Tiếng Anh) |
| **Báo cáo kỹ thuật** | [`baseline-report.pdf`](reports/final-report/baseline-report.pdf) · [`baseline-progress-report.docx`](reports/technical-report/baseline-progress-report.docx) | Báo cáo tổng kết và tiến độ triển khai hệ thống lab |
| **Bộ luật phát hiện** | [`detection-rules/README.md`](detection-rules/README.md) | Bảng tổng hợp toàn bộ Wazuh XML, Suricata rules và YARA rules (v1 & v2) |
| **Active Response Script** | [`yara_scanner.sh`](scripts/wazuh/yara_scanner.sh) | Script Bash nhận JSON từ Wazuh FIM, gọi YARA quét tệp mới và ghi log kích hoạt Rule `100005` |
| **Cấu hình Wazuh** | [`ossec.conf`](configs/wazuh/ossec.conf) · [`ossec-agent-scenario04.xml`](configs/wazuh/ossec-agent-scenario04.xml) · [`manager-ossec-template.xml`](configs/wazuh/manager-ossec-template.xml) | Cấu hình Wazuh Agent trên Ubuntu Target và mẫu cấu hình Manager (Active Response, Integration) |
| **Bằng chứng điều tra** | [`c2_traffic.pcap`](evidence/03-webshell-c2-hunting/c2_traffic.pcap) · [`malware_hash.txt`](evidence/03-webshell-c2-hunting/malware_hash.txt) | Gói tin C2 (`192.168.129.128:4444`) và mã băm MD5/SHA-256 của mẫu `victory_webshell.js` |
| **Ứng dụng mục tiêu** | [`targets/employee-management`](targets/employee-management/Readme.md) | Ứng dụng web Node.js/Express + MySQL dùng làm đối tượng giám sát trong lab |

---

## 5. Cấu trúc kho lưu trữ

```text
cybersecurity-home-lab/
├── configs/wazuh/                  # Cấu hình Wazuh Agent & mẫu cấu hình Manager
├── detection-rules/                # Bộ luật phát hiện tập trung (Wazuh XML, Suricata, YARA - v1 & v2)
├── docs/                           # Tài liệu dự án (VI/EN) & sơ đồ kiến trúc tổng thể
├── evidence/03-webshell-c2-hunting/# Chứng cứ điều tra số (PCAP, MD5/SHA-256 hash)
├── reports/                        # Báo cáo tiến độ & báo cáo tổng kết (PDF/DOCX)
├── scenarios/
│   ├── 01-ssh-bruteforce/          # Kịch bản 01: Phát hiện SSH Brute-Force
│   ├── 02-auto-ban/                # Kịch bản 02: SOAR Auto-Ban & Manual Ban
│   ├── 03-webshell-c2-hunting/     # Kịch bản 03: Webshell FIM+YARA & C2 Hunting
│   └── 04-sqli-suricata-detection/ # Kịch bản 04: SQLi, Suricata NIDS & Remediation
├── scripts/wazuh/                  # Script Active Response (yara_scanner.sh)
└── targets/employee-management/    # Ứng dụng web mục tiêu (Node.js / Express / MySQL)
```

---

## 6. Kỹ năng & Công nghệ áp dụng

- **SIEM & Log Engineering:** Wazuh Manager/Agent, File Integrity Monitoring (FIM), Custom Decoders & Rules, tương quan đa nguồn log (`eve.json` + `app.json`), MITRE ATT&CK Mapping.
- **NIDS & AppSec Remediation:** Suricata NIDS (viết chữ ký tùy chỉnh, phân tích `eve.json`), phân biệt tấn công thử (*Attempted*) với khai thác thành công (*Successful*), vá SQL Injection bằng Parameterized Query (`?`).
- **Malware & Network Forensics:** YARA rule authoring, `tcpdump`, Wireshark (Follow TCP/HTTP Stream), trích xuất IOC (File Hash, IP/Port C2, HTTP payload).
- **SOAR & Incident Response:** Wazuh Active Response (`firewall-drop`), Shuffle SOAR / n8n workflow, Telegram Bot, Wazuh REST API, cô lập mạng `iptables`, Quarantine & Linux hardening.

---

## 7. Hướng phát triển tiếp theo

- **Kiểm thử & chuẩn hóa bộ luật v2:** Chạy `wazuh-logtest`, `suricata -T` và `yara -s` để xác minh toàn bộ bộ luật v2 và lập bảng đo lường True Positive / False Positive.
- **Mở rộng SOAR cho Kịch bản 03 & 04:** Kết nối Rule `100005` (Webshell) và `100022` (SQLi thành công) vào Shuffle để tự động làm giàu IOC qua VirusTotal / AbuseIPDB và gửi nút cô lập có xác thực Telegram User ID.
- **Đóng gói tái hiện nhanh (IaC):** Bổ sung `docker-compose` cho tầng ứng dụng mục tiêu và tách rõ nhánh mã nguồn *vulnerable* / *patched* cho Kịch bản 04.
