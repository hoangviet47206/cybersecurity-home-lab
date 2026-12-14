# Kịch bản 01 — Phát hiện tấn công SSH Brute-Force

| Thuộc tính | Giá trị |
|---|---|
| **Phân nhóm** | **Nhóm 1 — Tấn công vành đai & Xâm nhập ban đầu (Perimeter)** · ✅ Hoàn thành |
| **MITRE ATT&CK** | `T1110.001` — Brute Force: Password Guessing |
| **Custom Rule** | `100001` (Level 10 · `frequency="5"` · `timeframe="60"` · `same_source_ip`) |
| **Nguồn log** | `sshd` qua `journald` / `/var/log/auth.log` trên Ubuntu Target (`:2222`) |
| **File luật** | [`detection-rules/wazuh/ssh_bruteforce.xml`](../../detection-rules/wazuh/ssh_bruteforce.xml) · [Bản v2](../../detection-rules/wazuh/ssh_bruteforce_v2.xml) |

---

## 1. Mục tiêu & Bài toán SOC

Mô phỏng tấn công dò mật khẩu SSH bằng **Hydra**, phân tích cách Wazuh xử lý sự kiện xác thực thất bại bằng luật mặc định (`5760`), từ đó thiết kế **Custom Rule `100001`** có ngưỡng kiểm soát rõ ràng làm tín hiệu đầu vào tin cậy cho lớp phản ứng tự động (SOAR / Active Response) ở [Kịch bản 02](../02-auto-ban/README.md).

### Tại sao cần Custom Rule `100001` khi Wazuh đã có luật mặc định?

Wazuh mặc định đã có các luật như `5760` (mỗi lần sai mật khẩu, Level 5), `5551` / `5763` / `40111` (nhiều lần thất bại). Tuy nhiên, trong vận hành SOC thực tế, viết rule riêng giúp:
- **Chủ động kiểm soát ngưỡng** (`5` lần / `60s` theo cùng IP nguồn) phù hợp với chính sách máy chủ SSH nội bộ.
- **Tách riêng tín hiệu kích hoạt Active Response**, tránh gắn trực tiếp `firewall-drop` vào các rule mặc định dễ thay đổi hoặc bắn lặp trên nhiều nhóm log (`pam`, `syslog`, `sshd`).
- **Chuẩn hóa nhãn MITRE ATT&CK** (`T1110.001`) và mô tả cảnh báo đồng nhất cho quy trình triage.

---

## 2. Kiến trúc & Luồng xử lý

<p align="center">
  <img src="diagrams/architecture.svg" width="100%" alt="Sơ đồ kiến trúc Kịch bản 01 - SSH Brute-Force Detection">
</p>

| Thành phần | Địa chỉ IP | Vai trò |
|---|---|---|
| **Kali Linux** | `192.168.129.128` | Chạy `Hydra` brute-force tài khoản `root` vào SSH port `2222` |
| **Ubuntu Target** | `192.168.129.129` | Chạy OpenSSH (`:2222`) và Wazuh Agent gửi sự kiện `journald` về Manager (`:1514/TCP`) |
| **Wazuh Manager** | `192.168.129.131` | Giải mã log `sshd`, khớp Rule `5760` và tương quan sinh cảnh báo Rule `100001` (Level 10) |

---

## 3. Triển khai & Bằng chứng thực nghiệm

### Bước 1 — Mô phỏng tấn công SSH Brute-Force từ Kali Linux

Thực thi dò mật khẩu SSH tới cổng `2222` trên Ubuntu Target bằng 4 luồng song song:

```bash
hydra -l root -P passwords.txt ssh://192.168.129.129:2222 -t 4
```

![Hydra thực thi brute-force SSH tới Ubuntu Target](screenshots/01-hydra-ssh-bruteforce.png)

### Bước 2 — Thu thập log xác thực & phân tích luật mặc định (`5760`)

Wazuh Agent thu thập sự kiện `sshd: authentication failed.` từ `journald`. Mỗi lần thử mật khẩu sai sinh một sự kiện khớp Rule mặc định `5760` (Level 5), kèm đầy đủ thông tin `data.srcip: 192.168.129.128`, `data.dstuser: root` và `full_log`.

![Danh sách sự kiện sshd authentication failed (Rule 5760) trên Wazuh](screenshots/02-wazuh-sshd-auth-failed-events.png)

![Chi tiết một sự kiện Rule 5760 cho thấy IP nguồn 192.168.129.128 và tài khoản root](screenshots/03-wazuh-rule-5760-event-details.png)

### Bước 3 — Tương quan sự kiện & Thiết kế Custom Rule `100001`

Khi không có luật tùy chỉnh có ngưỡng riêng, một đợt brute-force làm nổ đồng loạt nhiều luật mặc định khác nhau (`5760`, `5503`, `5551`, `2501`, `2502`, `5758`, `40111`), gây nhiễu hàng đợi cảnh báo của Analyst:

![Các cảnh báo mặc định nổ hàng loạt trong đợt tấn công SSH Brute-Force](screenshots/04-wazuh-correlated-auth-alerts.png)

Luật tùy chỉnh `100001` được định nghĩa trong [`detection-rules/wazuh/ssh_bruteforce.xml`](../../detection-rules/wazuh/ssh_bruteforce.xml) để gom tín hiệu từ `5760` theo tần suất và cùng IP nguồn:

```xml
<group name="local,syslog,sshd,">
  <rule id="100001" level="10" frequency="5" timeframe="60">
    <if_matched_sid>5760</if_matched_sid>
    <same_source_ip />
    <description>SSH Brute-Force Attack Detected: Nhận diện nhiều lần đăng nhập thất bại từ cùng một IP.</description>
    <mitre>
      <id>T1110.001</id>
    </mitre>
  </rule>
</group>
```

> Bằng chứng Rule `100001` kích hoạt thực tế cùng payload JSON đầy đủ (`id: "100001"`, `level: 10`, `T1110.001`) được ghi nhận trực tiếp trong log Active Response ở [Kịch bản 02](../02-auto-ban/screenshots/03-active-response-firewall-drop-log.png).

---

## 4. Đánh giá & Cải tiến Detection Engineering (v2)

- **Điểm đạt được:** Chuyển từ cảnh báo rời rạc (Level 5) sang cảnh báo tương quan có độ tin cậy cao (Level 10), sẵn sàng nối vào Active Response và SOAR.
- **Khoảng trống phát hiện ở v1:** Rule `100001` mới báo *nỗ lực* brute-force, chưa phân biệt trường hợp kẻ tấn công **đoán đúng mật khẩu** ngay sau đó.
- **Cải tiến đề xuất ([`ssh_bruteforce_v2.xml`](../../detection-rules/wazuh/ssh_bruteforce_v2.xml)):** Bổ sung **Rule `100002` (Level 14, `T1110.001` + `T1078`)** — kích hoạt khi IP vừa gây ra `100001` có sự kiện đăng nhập SSH thành công (`if_sid: 5715`) trong vòng 5 phút.

---

[← Quay về trang chủ](../../README.md) · [Kịch bản 02: SOAR Auto-Ban & Manual Ban →](../02-auto-ban/README.md)
