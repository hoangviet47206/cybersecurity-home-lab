# Kịch bản 04 — SQL Injection: Phát hiện bằng Suricata NIDS, Đối chiếu App Log & Vá mã nguồn

| Thuộc tính | Giá trị |
|---|---|
| **Phân nhóm** | **Nhóm 1 — Tấn công vành đai & Xâm nhập ban đầu (Perimeter)** · ✅ Hoàn thành |
| **MITRE ATT&CK** | `T1190` — Exploit Public-Facing Application |
| **Suricata NIDS Rules** | `SID 9000001` (Boolean/OR) · `SID 9000002` (UNION SELECT) — [`local-sqli.rules`](../../detection-rules/suricata/local-sqli.rules) ([v2](../../detection-rules/suricata/local-sqli-v2.rules)) |
| **Wazuh SIEM Rules** | `100020` (NIDS, L10) · `100021` (App nền, L3) · `100022` (SQLi thành công, L12) · `100023` (SQL error, L8) — [`sqli_detection.xml`](../../detection-rules/wazuh/sqli_detection.xml) ([v2](../../detection-rules/wazuh/sqli_detection_v2.xml)) |
| **Cấu hình bổ sung** | [`configs/wazuh/ossec-agent-scenario04.xml`](../../configs/wazuh/ossec-agent-scenario04.xml) |

---

## 1. Mục tiêu & Tư duy SOC cốt lõi

Trong vận hành SOC, **NIDS chỉ nhìn thấy gói tin đi vào (Attempted)** — không biết ứng dụng có thực sự bị khai thác hay không. Kịch bản này xây dựng mô hình **đối chiếu đa nguồn log** giữa **Suricata NIDS (`eve.json`)** và **Application JSON Log (`app.json`)** trên Wazuh để phân biệt rõ ba trạng thái:

| Trạng thái | Nguồn log xác nhận | Wazuh Rule | Mức độ |
|---|---|---|---|
| **Attempted** (thử khai thác) | Suricata NIDS (`eve.json`, SID `9000001–9000002`) | `100020` | Level 10 |
| **Probing / Error** (dò lỗi cú pháp SQL) | Application Log (`event_type: web_search_error`) | `100023` | Level 8 |
| **Successful** (khai thác thành công, rò rỉ dữ liệu) | Application Log (`status_code: 200`, `rows_returned: 4`) | `100022` | Level 12 |

> [!TIP]
> **Ghi chú kỹ thuật khi debug Wazuh:** Cả `eve.json` và `app.json` đều dùng `log_format: json`, nên `app.json` bị Rule mặc định `86600` khớp trước. Do đó Rule `100021` phải kế thừa `<if_sid>86600</if_sid>` kết hợp kiểm tra trường `app: employee-management` và `endpoint: /lab/search` để tách đúng luồng log ứng dụng.

---

## 2. Kiến trúc & Luồng xử lý

<p align="center">
  <img src="diagrams/architecture.svg" width="100%" alt="Sơ đồ kiến trúc Kịch bản 04 - SQL Injection với Suricata NIDS và Wazuh">
</p>

---

## 3. Triển khai & Bằng chứng thực nghiệm

### Giai đoạn 1 — Tạo bề mặt tấn công có kiểm soát trên Lab VM

Ứng dụng `employee-management` được kết nối tới MySQL nội bộ (`classicmodels`) trên Ubuntu Target và bổ sung route thử nghiệm `GET /lab/search` (nối chuỗi SQL trực tiếp) kèm hàm ghi log cấu trúc ra `/var/log/employee-app/app.json`.

> *Lưu ý:* Route `/lab/search` cố tình chứa lỗ hổng chỉ được thêm tạm thời trên máy ảo lab để thực hành kịch bản này; mã nguồn sạch của ứng dụng trong `targets/employee-management/` không chứa lỗ hổng này.

![Khởi chạy MySQL nội bộ và kiểm tra cấu hình môi trường ứng dụng](screenshots/01-mysql-local-setup.png)

![Mã nguồn route /lab/search chứa lỗ hổng nối chuỗi SQL và ghi log app.json](screenshots/02-vulnerable-code.png)

Kiểm chứng trên Ubuntu Target: truy vấn bình thường (`?q=Murphy`) trả về `count: 1`, trong khi payload `' OR '1'='1` trích xuất toàn bộ bảng (`count: 4`, `rows_returned: 4`):

![Đối chiếu kết quả truy vấn hợp lệ (1 bản ghi) và payload SQLi (4 bản ghi) trong app.json](screenshots/03-sqli-exploit-applog.png)

---

### Giai đoạn 2 — Khai thác từ Kali & Phát hiện bằng Suricata NIDS

Triển khai bộ chữ ký [`local-sqli.rules`](../../detection-rules/suricata/local-sqli.rules) (`SID 9000001` cho Boolean/OR và `SID 9000002` cho `UNION SELECT`) trên Suricata:

![Cấu hình hai chữ ký Suricata tùy chỉnh SID 9000001 và 9000002](screenshots/04-suricata-rules.png)

Thực thi khai thác từ Kali Linux (`192.168.129.128`):

```bash
curl -G "http://192.168.129.129:8000/lab/search" --data-urlencode "q=' OR '1'='1"
```

![Kali trích xuất thành công 4 bản ghi nhân viên qua lỗ hổng SQL Injection](screenshots/05-sqli-exploit-from-kali.png)

Suricata ghi nhận cảnh báo tức thời trong `/var/log/suricata/eve.json` với `src_ip: 192.168.129.128`, `dest_port: 8000` và URI chứa payload đã mã hóa:

![Cảnh báo CUSTOM SQLi trong /var/log/suricata/eve.json](screenshots/06-suricata-eve-alert.png)

---

### Giai đoạn 3 — Tương quan SIEM (Wazuh) & Network Forensics (Wireshark)

Trên Wazuh Threat Hunting, ba lớp cảnh báo nổ khớp mốc thời gian (`100020` từ NIDS, `100022` xác nhận khai thác thành công từ App Log, `100023` khi dò lỗi cú pháp SQL), cùng ánh xạ `T1190`:

![Tổng quan ba cảnh báo 100020, 100022 và 100023 trên Wazuh Dashboard](screenshots/07-wazuh-sqli-alerts-overview.png)

![Chi tiết cảnh báo Rule 100022 (Level 12) xác nhận rò rỉ 4 bản ghi](screenshots/08-wazuh-rule-100022-details.png)

Kiểm chứng ở tầng gói tin bằng Wireshark (**Follow HTTP Stream**) xác nhận rõ request `GET /lab/search?q=%27+OR+%271%27%3d%271` và response `200 OK` trả về dữ liệu nhân viên dạng cleartext:

![HTTP Stream trên Wireshark xác nhận payload tấn công và dữ liệu rò rỉ trong response](screenshots/09-wireshark-sqli-http-stream.png)

---

### Giai đoạn 4 — Vá lỗi mã nguồn (Remediation) & Kiểm chứng

Thay thế câu lệnh nối chuỗi bằng **Parameterized Query (`?`)**:

```javascript
// Trước khi vá (dính SQL Injection)
const sql = `SELECT employeeNumber, firstName, lastName, email, jobTitle
             FROM employees WHERE lastName LIKE '%${keyword}%'`;
const [rows] = await pool.query(sql);

// Sau khi vá (Parameterized Query)
const sql = "SELECT employeeNumber, firstName, lastName, email, jobTitle FROM employees WHERE lastName LIKE ?";
const [rows] = await pool.query(sql, [`%${keyword}%`]);
```

Kiểm tra lại mã nguồn đã vá và đối chiếu `/var/log/employee-app/app.json`: truy vấn hợp lệ `Murphy` vẫn trả `rows_returned: 1`, còn payload `' OR '1'='1` bị vô hiệu hóa hoàn toàn (`rows_returned: 0`):

![Xác nhận mã nguồn đã chuyển sang Parameterized Query và log app.json ghi nhận rows_returned: 0](screenshots/10-patched-code-verification.png)

![Kiểm chứng từ Kali: tìm kiếm hợp lệ hoạt động bình thường, payload SQLi trả về count: 0](screenshots/11-remediation-verified.png)

---

## 4. Đánh giá & Cải tiến Detection Engineering (v2)

Sau khi kiểm chứng toàn bộ luồng v1, có 4 điểm yếu về độ bao phủ và false positive đã được phân tích và khắc phục trong bản v2 ([`local-sqli-v2.rules`](../../detection-rules/suricata/local-sqli-v2.rules) & [`sqli_detection_v2.xml`](../../detection-rules/wazuh/sqli_detection_v2.xml)):

| Hạn chế ở v1 | Cách khắc phục trong v2 |
|---|---|
| Sau khi đã vá lỗ hổng, payload SQLi vẫn trả `status_code: 200` (nhưng `rows_returned: 0`), khiến Rule `100022` v1 vẫn báo "Successful SQLi" | Rule `100022` v2 bổ sung điều kiện `rows_returned` phải `>= 1` (`^[1-9]\d*$`) |
| Payload không có khoảng trắng (`'OR'1'='1`) hoặc dạng số (`1 OR 1=1`) vượt qua Suricata SID `9000001` | Mở rộng regex `9000001` (`rev:2`), thêm `9000003` (numeric tautology) và `9000004` (comment terminator `--`, `#`, `/*`) |
| Chỉ kiểm tra URI (`GET`), bỏ lọt payload gửi qua `POST` body | Bổ sung `SID 9000005` kiểm tra `http.request_body` |
| Chưa gom chuỗi quét tự động (`sqlmap`) | Bổ sung Wazuh Rule `100024` (Level 13, `T1190` + `T1595.002`) khi có ≥ 5 cảnh báo `100020` / 120s từ cùng IP |

---

[← Kịch bản 02: SOAR Auto-Ban & Manual Ban](../02-auto-ban/README.md) · [Trang chủ](../../README.md) · [Chuyển sang Nhóm 2 — Kịch bản 03: Webshell & C2 →](../03-webshell-c2-hunting/README.md)
