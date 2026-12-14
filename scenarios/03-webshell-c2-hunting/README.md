# Kịch bản 03 — Phát hiện Webshell (FIM + YARA), Điều tra C2 & Cô lập Mạng

| Thuộc tính | Giá trị |
|---|---|
| **Phân nhóm** | **Nhóm 2 — Sau xâm nhập & Điều tra nội bộ (Post-Compromise · Linux)** · ✅ Hoàn thành |
| **MITRE ATT&CK** | `T1505.003` (Server Software Component: Web Shell) · `T1059.004` (Unix Shell) |
| **Custom Rule & Decoder** | Decoder `custom-yara-webshell` · Rule `100005` (Level 12) |
| **Công cụ & Cơ chế** | Wazuh FIM realtime (`rule 554`) · YARA · `yara_scanner.sh` · `tcpdump` · Wireshark · `iptables` |
| **Artifacts & Evidence** | [`webshell_detection.yar`](../../detection-rules/yara/webshell_detection.yar) ([v2](../../detection-rules/yara/webshell_detection_v2.yar)) · [`webshell_detection.xml`](../../detection-rules/wazuh/webshell_detection.xml) ([v2](../../detection-rules/wazuh/webshell_detection_v2.xml)) · [`yara_scanner.sh`](../../scripts/wazuh/yara_scanner.sh) · [`c2_traffic.pcap`](../../evidence/03-webshell-c2-hunting/c2_traffic.pcap) · [`malware_hash.txt`](../../evidence/03-webshell-c2-hunting/malware_hash.txt) |

---

## 1. Mục tiêu

Mô phỏng trọn vẹn quy trình ứng phó sự cố (**Incident Response**) đa lớp từ Endpoint tới Network khi máy chủ web Node.js (`employee-management`) bị tải lên Webshell và mở kết nối ra máy chủ Command & Control (C2):

1. **Detection:** Giám sát thư mục `public/uploads` bằng Wazuh FIM thời gian thực; tự động gọi YARA quét tệp mới và sinh cảnh báo Level 12 trên SIEM.
2. **Network Forensics:** Thu giữ lưu lượng mạng bằng `tcpdump`, phân tích TCP Stream trên Wireshark để xác nhận hành vi kết nối ra C2 và dữ liệu bị lộ.
3. **Containment, Eradication & Hardening:** Cô lập IP C2 hai chiều bằng `iptables`, cách ly mã độc vào `/var/quarantine` (`chmod 000`), và siết quyền thư mục upload (`777` → `755`).

---

## 2. Kiến trúc & Luồng xử lý

<p align="center">
  <img src="diagrams/architecture.svg" width="100%" alt="Sơ đồ kiến trúc Kịch bản 03 - Webshell Detection và C2 Hunting">
</p>

---

## 3. Triển khai & Bằng chứng thực nghiệm

### Giai đoạn 1 — Phát hiện Webshell trên Endpoint (FIM + YARA → Rule `100005`)

Thư mục `targets/employee-management/public/uploads` được khai báo `<directories realtime="yes" check_all="yes">` trong [`configs/wazuh/ossec.conf`](../../configs/wazuh/ossec.conf). Ngay khi tệp webshell xuất hiện, FIM phát sinh sự kiện tạo tệp mới (`rule 554`), kích hoạt Active Response [`yara_scanner.sh`](../../scripts/wazuh/yara_scanner.sh) chạy YARA quét tệp và ghi kết quả vào `/var/ossec/logs/active-responses.log`:

![YARA khớp chữ ký Webshell_Detection và ghi log active-responses.log](screenshots/01-yara-webshell-match.png)

Wazuh Manager giải mã dòng log `wazuh-yara:` bằng decoder `custom-yara-webshell` và kích hoạt **Rule `100005` (Level 12, `T1505.003`)**:

![Cảnh báo Rule 100005 hiển thị trên Wazuh Threat Hunting](screenshots/02-wazuh-rule-100005-overview.png)

![Chi tiết cảnh báo Rule 100005 kèm ánh xạ MITRE ATT&CK T1505.003](screenshots/03-wazuh-rule-100005-details.png)

---

### Giai đoạn 2 — Điều tra mạng & Truy vết C2 (`tcpdump` + Wireshark)

Sau khi nhận cảnh báo webshell, Analyst thu giữ gói tin trên giao diện `ens34` nhằm xác định liệu mã độc đã thực thi và liên lạc ra ngoài hay chưa:

```bash
sudo tcpdump -i ens34 -s 0 "(port 8000 or host 192.168.129.128)" -w ~/c2_traffic.pcap
```

![Bắt gói tin mạng bằng tcpdump trên giao diện ens34](screenshots/04-tcpdump-c2-capture.png)

Mở tệp [`c2_traffic.pcap`](../../evidence/03-webshell-c2-hunting/c2_traffic.pcap) bằng Wireshark và dùng **Follow TCP Stream (`tcp.stream eq 0`)** cho thấy máy chủ nạn nhân `192.168.129.129:48602` đã chủ động bắt tay TCP (SYN → SYN-ACK → ACK) tới `192.168.129.128:4444` và truyền dữ liệu cleartext (`whoami_output`):

![Phân tích TCP Stream trên Wireshark xác nhận kết nối C2 ra cổng 4444](screenshots/05-wireshark-c2-tcp-stream.png)

---

### Giai đoạn 3 — Cô lập, Cách ly & Gia cố hệ thống

Sau khi xác định chính xác IOC, Analyst thực hiện ứng phó theo trình tự:

```bash
# 1. Containment: chặn hai chiều IP C2
sudo iptables -I INPUT  1 -s 192.168.129.128 -j DROP
sudo iptables -I OUTPUT 1 -d 192.168.129.128 -j DROP

# 2. Eradication & Quarantine: di chuyển mẫu mã độc, thu hồi toàn bộ quyền đọc/ghi/thực thi
sudo mkdir -p /var/quarantine
sudo mv ~/cybersecurity-home-lab/targets/employee-management/public/uploads/victory_webshell.js /var/quarantine/
sudo chmod 000 /var/quarantine/victory_webshell.js

# 3. Hardening: thu hẹp quyền thư mục uploads từ 777 về 755
chmod 755 ~/cybersecurity-home-lab/targets/employee-management/public/uploads
```

![Thực thi chặn iptables hai chiều, cách ly tệp vào /var/quarantine và siết quyền chmod 755](screenshots/06-containment-eradication.png)

---

## 4. Bảng tổng hợp IOC (Indicators of Compromise)

| Loại IOC | Giá trị | Ghi chú |
|---|---|---|
| **Tên tệp mã độc** | `victory_webshell.js` | Vị trí ban đầu: `public/uploads/victory_webshell.js` |
| **MD5** | `b2670ea72a3e46bd9c9ced6009324a14` | Lưu trong [`malware_hash.txt`](../../evidence/03-webshell-c2-hunting/malware_hash.txt) |
| **SHA-256** | `481e48652876af52384785a2c703619acf4cc462c414189222aaa52e92d0e7e3` | Dùng để tra cứu Threat Intel (VirusTotal) |
| **C2 Server** | `192.168.129.128:4444/TCP` | Reverse shell listener trên Kali Linux |
| **Bằng chứng PCAP** | [`c2_traffic.pcap`](../../evidence/03-webshell-c2-hunting/c2_traffic.pcap) | 19 gói tin, xác nhận `tcp.stream eq 0` gửi `whoami_output` |

---

## 5. Đánh giá & Cải tiến Detection Engineering (v2)

- **Giảm False Positive cho YARA ([`webshell_detection_v2.yar`](../../detection-rules/yara/webshell_detection_v2.yar)):** Bản v1 dùng điều kiện `any of them` với các chuỗi phổ biến (`Buffer.from(`, `eval(`, `system(`) dễ báo nhầm trên thư viện hợp lệ. Bản v2 tách rule theo ngôn ngữ và yêu cầu tổ hợp hành vi (`child_process` + hàm thực thi + `req.query`/`net.connect`/`/bin/sh`).
- **Tách trường trong Decoder ([`webshell_detection_v2.xml`](../../detection-rules/wazuh/webshell_detection_v2.xml)):** Bản v1 mới chỉ dùng `<prematch>`, chưa trích trường dữ liệu. Bản v2 tách `yara_rule` và `yara_file` để lọc trên dashboard và làm đầu vào cho playbook tự động cách ly tệp.
- **Gia cố script Active Response ([`yara_scanner.sh`](../../scripts/wazuh/yara_scanner.sh)):** Đã bổ sung nháy kép bảo vệ biến `"$INPUT_JSON"`, xử lý trường hợp `jq` trả rỗng và thêm cờ `-w` để output YARA sạch.

---

[← Quay về trang chủ](../../README.md) · [Kịch bản 05: Encoded PowerShell (Windows) →](../05-windows-powershell-execution/README.md)
