/*
    webshell_detection_v2.yar - Bộ chữ ký Webshell / Reverse Shell (bản tăng cường)

    Cải tiến so với v1 (webshell_detection.yar):
      - v1 dùng "any of them" với các chuỗi rất phổ biến (Buffer.from(, system(, eval()
        -> dễ báo nhầm (false positive) trên mã Node.js/PHP hợp lệ.
      - v2 yêu cầu KẾT HỢP nhiều dấu hiệu: hàm thực thi lệnh + nguồn đầu vào/kết nối mạng.
      - Tách rule theo ngôn ngữ để cảnh báo rõ ngữ cảnh hơn.

    Trạng thái: CHƯA kiểm thử lại trong lab - chạy `yara -s` với mẫu webshell và
    thư mục mã nguồn sạch của ứng dụng trước khi thay thế v1.
*/

rule Webshell_NodeJS_CommandExec
{
    meta:
        description = "Node.js webshell/reverse shell: child_process kết hợp đầu vào HTTP hoặc kết nối mạng"
        author      = "Nguyen Hoang Viet"
        mitre       = "T1505.003, T1059.004"
        severity    = "high"
        version     = "2.0"

    strings:
        $cp      = "child_process" ascii
        $exec    = /\.(exec|execSync|spawn|spawnSync|execFile)\s*\(/ ascii
        $req     = /req\.(query|body|params|headers)/ ascii
        $net     = /net\.(connect|Socket|createConnection)/ ascii
        $shell   = /\/bin\/(ba)?sh/ ascii
        $devtcp  = "/dev/tcp/" ascii

    condition:
        filesize < 200KB and $cp and $exec and ($req or $net or $shell or $devtcp)
}

rule Webshell_PHP_Generic
{
    meta:
        description = "PHP webshell: hàm thực thi lệnh kết hợp biến đầu vào người dùng hoặc mã hóa che giấu"
        author      = "Nguyen Hoang Viet"
        mitre       = "T1505.003"
        severity    = "high"
        version     = "2.0"

    strings:
        $php     = "<?php" nocase
        $func    = /(eval|assert|system|shell_exec|passthru|popen|proc_open|exec)\s*\(/ nocase
        $input   = /\$_(GET|POST|REQUEST|COOKIE|SERVER)/
        $obf     = /(base64_decode|gzinflate|str_rot13)\s*\(/ nocase

    condition:
        filesize < 200KB and $php and $func and ($input or $obf)
}

rule ReverseShell_Indicators
{
    meta:
        description = "Chuỗi đặc trưng của reverse shell trong script"
        author      = "Nguyen Hoang Viet"
        mitre       = "T1059.004"
        severity    = "high"
        version     = "2.0"

    strings:
        $s1 = "/dev/tcp/" ascii
        $s2 = "bash -i" ascii
        $s3 = /nc(at)?\s+(-\w+\s+)*-e\s/ ascii
        $s4 = "mkfifo" ascii
        $s5 = /0<&\d+;?\s*exec/ ascii

    condition:
        filesize < 200KB and 2 of them
}
