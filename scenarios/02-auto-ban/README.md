# Kịch bản 02 — SOAR: Auto-Ban & Manual Ban qua Telegram

| Thuộc tính | Giá trị |
|---|---|
| **Phân nhóm** | **Nhóm 1 — Tấn công vành đai & Xâm nhập ban đầu (Perimeter)** · ✅ Hoàn thành |
| **Rule kích hoạt** | `100001` (Level 10 · SSH Brute-Force · `T1110.001`) |
| **Hướng A (Auto-Ban)** | Wazuh Active Response (`firewall-drop`) → `iptables DROP` trên Ubuntu Target |
| **Hướng B (Manual Ban)** | Wazuh Integration → **Shuffle SOAR** → Telegram Bot (`[Ban]`) → Wazuh REST API (`:55000`) |
| **Cấu hình mẫu** | [`configs/wazuh/manager-ossec-template.xml`](../../configs/wazuh/manager-ossec-template.xml) |

---

## 1. Mục tiêu

Mở rộng [Kịch bản 01](../01-ssh-bruteforce/README.md) từ mức *phát hiện* lên *ứng phó sự cố*, triển khai và so sánh hai cơ chế phản ứng phổ biến trong SOC:

| Mô hình | Cơ chế thực thi | Người ra quyết định | Trường hợp áp dụng |
|---|---|---|---|
| **Hướng A — Auto-Ban** | Wazuh Active Response tự gọi `firewall-drop` | Hệ thống (tự động) | Tấn công rõ ràng, độ tin cậy cao, cần cắt kết nối tức thời |
| **Hướng B — Manual Ban** | Wazuh → Shuffle SOAR → Telegram → Analyst bấm **Ban** → Wazuh API | SOC Analyst (Human-in-the-loop) | Cảnh báo cần xác minh ngữ cảnh để tránh chặn nhầm IP hợp lệ |

> [!NOTE]
> **Ghi chú về nền tảng SOAR:** Trong quá trình xây dựng lab, luồng webhook/Telegram ban đầu được thử nghiệm bằng **n8n + ngrok**, sau đó chuyển sang **Shuffle SOAR** (nền tảng chuyên dụng cho SOC, tích hợp sẵn ứng dụng Wazuh & Telegram). Toàn bộ ảnh chụp workflow bên dưới thuộc phiên bản **Shuffle SOAR**.
> Khi kiểm thử Hướng B, cần tạm tắt `<active-response>` tự động của Rule `100001` để IP tấn công không bị chặn trước khi Analyst bấm nút.

---

## 2. Kiến trúc & Luồng xử lý

<p align="center">
  <img src="diagrams/architecture.svg" width="100%" alt="Sơ đồ kiến trúc Kịch bản 02 - SOAR Auto-Ban và Manual Ban">
</p>

---

## 3. Kết quả thực nghiệm

### Hướng A — Auto-Ban (Wazuh Active Response)

1. **Tấn công bị chặn tức thời:** Khi Hydra vượt ngưỡng Rule `100001`, kết nối SSH bị treo và kiểm tra `ping -c 4 192.168.129.129` từ Kali ghi nhận `100% packet loss`.

![Hydra bị chặn và ping mất gói 100% sau khi Auto-Ban kích hoạt](screenshots/01-hydra-blocked-after-autoban.png)

2. **Log thực thi Active Response trên Ubuntu Target:** `/var/ossec/logs/active-responses.log` ghi nhận lệnh `active-response/bin/firewall-drop` được kích hoạt trực tiếp bởi cảnh báo `rule.id: "100001"` (`level: 10`, `T1110.001`) đối với IP nguồn `192.168.129.128`.

![Log active-responses.log ghi nhận firewall-drop thực thi theo Rule 100001](screenshots/03-active-response-firewall-drop-log.png)

3. **Tường lửa `iptables` xác nhận luật DROP:** Bảng `INPUT` và `FORWARD` trên Ubuntu Target đã chèn luật `DROP` chặn toàn bộ lưu lượng từ `192.168.129.128`.

![Bảng iptables xác nhận luật DROP cho IP 192.168.129.128](screenshots/04-iptables-drop-attacker.png)

4. **Thông báo thời gian thực trên Telegram:** Bot gửi thông tin máy nạn nhân (`ubuntu-target`), mức độ cảnh báo, IP tấn công và tài khoản bị nhắm mục tiêu (`root`).

![Telegram Bot gửi luồng cảnh báo tấn công SSH thời gian thực](screenshots/02-telegram-alert-feed.png)

---

### Hướng B — Manual Ban (Shuffle SOAR + Telegram Human-in-the-loop)

Luồng phản ứng bán tự động gồm hai workflow trên **Shuffle SOAR**:

- **`Wazuh_SOC`:** Nhận webhook JSON từ Wazuh Manager, lọc điều kiện `$exec.rule.id == 100001` rồi gửi cảnh báo kèm nút **Khóa (Ban) IP này ngay!** qua Telegram Bot.

![Shuffle workflow Wazuh_SOC lọc Rule 100001 và gửi Telegram](screenshots/05-shuffle-workflow-wazuh-soc.png)

- **`Tele_to_Wazuh`:** Nhận callback webhook khi Analyst nhấn nút trên Telegram và gửi HTTP request tới Wazuh REST API (`:55000`) để kích hoạt `firewall-drop` trên Agent.

![Shuffle workflow Tele_to_Wazuh nhận callback từ Telegram và gọi Wazuh API](screenshots/06-shuffle-workflow-tele-to-wazuh.png)

- **Thao tác của SOC Analyst trên Telegram:** Sau khi xem ngữ cảnh cảnh báo (IP, tài khoản, mức độ), Analyst nhấn nút **Khóa (Ban) IP này ngay!**; hệ thống xác nhận đã tiếp nhận lệnh và tiến hành chặn trên tường lửa Ubuntu.

![Thông báo tấn công trên Telegram kèm nút Khóa (Ban) IP](screenshots/07-telegram-alert-ban-button.png)

![Phản hồi xác nhận hệ thống SOC đã tiếp nhận lệnh Ban thủ công](screenshots/08-telegram-manual-ban-ack.png)

---

## 4. So sánh vận hành & Lưu ý bảo mật (Production Hardening)

| Tiêu chí | Auto-Ban (Active Response) | Manual Ban (Shuffle + Telegram) |
|---|---|---|
| **Thời gian phản ứng (MTTR)** | Gần như tức thời (vài giây) | Phụ thuộc thời gian triage của Analyst |
| **Rủi ro False Positive / Tự khóa** | Cao hơn nếu thiếu IP allowlist | Thấp hơn nhờ bước xác minh thủ công |
| **Khả năng mở rộng** | Giới hạn trong lệnh trên Agent | Dễ nối thêm Threat Intel, Ticket (TheHive/Jira), Slack |

### Các điểm cần gia cố khi đưa vào môi trường thật
- **Xác thực người bấm nút:** Kiểm tra `callback_query.from.id` theo danh sách Telegram User ID được phép trong workflow `Tele_to_Wazuh` để ngăn truy cập trái phép vào webhook công khai.
- **Bảo vệ IP quản trị (Allowlist):** Khai báo `<white_list>` trong `ossec.conf` cho IP của quản trị viên / Wazuh Manager để tránh bị tự chặn do cấu hình sai hoặc IP spoofing.
- **Truy vết & hoàn tác:** Bổ sung nút **Unban**, giới hạn thời gian chặn (`<timeout>600</timeout>`) và ghi nhận audit log đầy đủ (ai bấm Ban, thời điểm nào, cho alert ID nào).

---

[← Kịch bản 01: SSH Brute-Force](../01-ssh-bruteforce/README.md) · [Trang chủ](../../README.md) · [Kịch bản 04: SQLi & Suricata NIDS →](../04-sqli-suricata-detection/README.md)
