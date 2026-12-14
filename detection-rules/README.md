# Detection Rules

Bộ luật phát hiện tập trung của lab, chia theo engine và theo hai nhóm kịch bản (**Perimeter** và **Post-Compromise**). Mỗi rule được gắn MITRE ATT&CK và liên kết tới kịch bản kiểm chứng tương ứng.

> [!NOTE]
> **v1** = phiên bản đã triển khai và kiểm chứng trong lab (khớp ảnh minh chứng).
> **v2** = phiên bản tăng cường sau review (giảm false positive, chống bypass, thêm tương quan). Dùng **cùng rule ID / SID** để thay thế v1, vì vậy chỉ nạp **một** trong hai bản.
> **🧪** = sẵn sàng triển khai, chưa chạy kiểm thử lại trong lab.

## 1. Luật Linux & NIDS (Kịch bản 01–04)

| ID | Engine | Level | Mô tả | MITRE | Kịch bản | v1 | v2 |
|---|---|:---:|---|---|---|:---:|:---:|
| `100001` | Wazuh | 10 | ≥ 5 lần SSH login thất bại / 60s từ cùng IP | T1110.001 | [01](../scenarios/01-ssh-bruteforce/README.md) | ✅ | ✅ |
| `100002` | Wazuh | 14 | Login SSH thành công ngay sau chuỗi brute-force | T1110.001, T1078 | [01](../scenarios/01-ssh-bruteforce/README.md) | — | 🧪 |
| `100005` | Wazuh | 12 | YARA phát hiện webshell trong thư mục upload | T1505.003 | [03](../scenarios/03-webshell-c2-hunting/README.md) | ✅ | 🧪 |
| `100020` | Wazuh | 10 | Suricata NIDS phát hiện SQLi attempt | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | ✅ | 🧪 |
| `100021` | Wazuh | 3 | Log ứng dụng: request tới `/lab/search` (rule nền) | — | [04](../scenarios/04-sqli-suricata-detection/README.md) | ✅ | ✅ |
| `100022` | Wazuh | 12 | Log ứng dụng xác nhận SQLi **thành công** | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | ✅ | 🧪 |
| `100023` | Wazuh | 8 | Lỗi SQL do đầu vào (dò lỗi / probing) | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | ✅ | ✅ |
| `100024` | Wazuh | 13 | ≥ 5 SQLi attempt từ cùng IP / 120s | T1190, T1595.002 | [04](../scenarios/04-sqli-suricata-detection/README.md) | — | 🧪 |
| `9000001` | Suricata | — | SQLi Boolean/OR payload | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | ✅ | 🧪 |
| `9000002` | Suricata | — | SQLi `UNION SELECT` | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | ✅ | 🧪 |
| `9000003` | Suricata | — | SQLi tautology dạng số (`1 OR 1=1`) | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | — | 🧪 |
| `9000004` | Suricata | — | SQLi comment terminator (`' --`, `' #`) | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | — | 🧪 |
| `9000005` | Suricata | — | SQLi trong POST body | T1190 | [04](../scenarios/04-sqli-suricata-detection/README.md) | — | 🧪 |
| `Webshell_Detection` | YARA | high | Chuỗi hàm nguy hiểm PHP/Node.js | T1505.003 | [03](../scenarios/03-webshell-c2-hunting/README.md) | ✅ | — |
| `Webshell_NodeJS_CommandExec` | YARA | high | `child_process` + đầu vào HTTP / kết nối mạng | T1505.003 | [03](../scenarios/03-webshell-c2-hunting/README.md) | — | 🧪 |
| `Webshell_PHP_Generic` | YARA | high | Hàm thực thi + `$_GET/$_POST` hoặc obfuscation | T1505.003 | [03](../scenarios/03-webshell-c2-hunting/README.md) | — | 🧪 |
| `ReverseShell_Indicators` | YARA | high | ≥ 2 dấu hiệu reverse shell | T1059.004 | [03](../scenarios/03-webshell-c2-hunting/README.md) | — | 🧪 |

## 2. Luật Windows & Active Directory Post-Compromise (Kịch bản 05–07)

Nguồn: [`wazuh/windows_post_compromise.xml`](wazuh/windows_post_compromise.xml)

| ID | Engine | Level | Nguồn sự kiện | Mô tả | MITRE | Kịch bản | Trạng thái |
|---|---|:---:|---|---|---|---|:---:|
| `100030` | Wazuh | 10 | Sysmon ID `1` | Thực thi PowerShell mã hóa (`-enc`) / tải payload | T1059.001 | [05](../scenarios/05-windows-powershell-execution/README.md) | 🧪 |
| `100031` | Wazuh | 10 | PowerShell ID `4104` | ScriptBlock chứa lệnh đáng ngờ (`IEX`, `DownloadString`...) | T1059.001, T1027 | [05](../scenarios/05-windows-powershell-execution/README.md) | 🧪 |
| `100032` | Wazuh | 12 | Sysmon ID `10` | Truy cập bộ nhớ `lsass.exe` (đã loại trừ tiến trình sạch) | T1003.001 | [06](../scenarios/06-windows-credential-access/README.md) | 🧪 |
| `100033` | Wazuh | 11 | Security ID `4769` | Kerberoasting: yêu cầu TGS mã hóa RC4 (`0x17`) | T1558.003 | [06](../scenarios/06-windows-credential-access/README.md) | 🧪 |
| `100034` | Wazuh | 9 | Security ID `4698` | Tạo Scheduled Task mới (Persistence) | T1053.005 | [07](../scenarios/07-windows-persistence-lateral-movement/README.md) | 🧪 |
| `100035` | Wazuh | 10 | Sysmon ID `13` | Ghi khóa Registry `Run` / `RunOnce` (Persistence) | T1547.001 | [07](../scenarios/07-windows-persistence-lateral-movement/README.md) | 🧪 |
| `100036` | Wazuh | 12 | System ID `7045` | Cài đặt dịch vụ thực thi từ xa (`PSEXESVC` / Lateral Movement) | T1021.002, T1569.002 | [07](../scenarios/07-windows-persistence-lateral-movement/README.md) | 🧪 |

## 3. Cấu trúc thư mục

```text
detection-rules/
├── wazuh/
│   ├── ssh_bruteforce.xml          # v1 - rule 100001
│   ├── ssh_bruteforce_v2.xml       # v2 - 100001 + 100002
│   ├── webshell_detection.xml      # v1 - decoder + rule 100005
│   ├── webshell_detection_v2.xml   # v2 - decoder tách trường yara_rule / yara_file
│   ├── sqli_detection.xml          # v1 - rules 100020-100023
│   ├── sqli_detection_v2.xml       # v2 - 100020-100024
│   └── windows_post_compromise.xml # Windows AD / Sysmon rules 100030-100036
├── suricata/
│   ├── local-sqli.rules            # v1 - SID 9000001-9000002
│   └── local-sqli-v2.rules         # v2 - SID 9000001-9000005
└── yara/
    ├── webshell_detection.yar      # v1
    └── webshell_detection_v2.yar   # v2
```

## 4. Triển khai & kiểm thử

```bash
# Wazuh Manager: rule & decoder
sudo cp wazuh/<file>.xml /var/ossec/etc/rules/local_rules.xml
sudo /var/ossec/bin/wazuh-logtest
sudo systemctl restart wazuh-manager

# Suricata (Ubuntu Target)
sudo cp suricata/local-sqli.rules /var/lib/suricata/rules/
sudo suricata -T -c /etc/suricata/suricata.yaml
sudo systemctl restart suricata

# YARA (Ubuntu Target)
sudo cp yara/webshell_detection.yar /var/ossec/etc/rules/yara/
yara -s yara/webshell_detection.yar <mẫu-webshell>
yara -r yara/webshell_detection.yar <thư-mục-mã-nguồn-sạch>
```
