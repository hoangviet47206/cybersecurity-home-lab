#!/bin/bash
# -----------------------------------------------------------------------------
# yara_scanner.sh - Wazuh Active Response: quét tệp vừa tạo/sửa bằng YARA
#
# Triển khai : /var/ossec/active-response/bin/yara_scanner.sh
#              chown root:wazuh, chmod 750
# Kích hoạt  : Wazuh FIM (rule 554 - file added) -> <active-response>
# Đầu ra     : /var/ossec/logs/active-responses.log
#              -> decoder "custom-yara-webshell" -> rule 100005 (level 12)
# Phụ thuộc  : yara, jq
# -----------------------------------------------------------------------------

YARA_PATH="/usr/bin/yara"
RULES_PATH="/var/ossec/etc/rules/yara/webshell_detection.yar"
LOG_FILE="/var/ossec/logs/active-responses.log"

# Wazuh truyền alert dạng JSON qua STDIN (một dòng)
read -r INPUT_JSON

# Trích xuất đường dẫn tệp do FIM phát hiện
FILENAME=$(echo "$INPUT_JSON" | jq -r '.parameters.alert.syscheck.path // empty')

# Bỏ qua nếu không có đường dẫn hợp lệ
if [ -z "$FILENAME" ] || [ ! -f "$FILENAME" ]; then
    exit 0
fi

# Quét tệp; -w: tắt cảnh báo của YARA để output chỉ chứa kết quả khớp
YARA_RESULT=$("$YARA_PATH" -w "$RULES_PATH" "$FILENAME" 2>/dev/null)

if [ -n "$YARA_RESULT" ]; then
    # Định dạng log phải bắt đầu bằng "wazuh-yara:" để khớp decoder
    echo "wazuh-yara: Malware detected! Rule: $YARA_RESULT - File: $FILENAME" >> "$LOG_FILE"
fi

exit 0
