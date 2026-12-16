#!/usr/bin/env bash
# check_env.sh — kiểm tra môi trường làm việc của Chương 0 (WSL2 + Ubuntu 24.04).
# Cách chạy:  bash check_env.sh
# Yêu cầu: script không dừng giữa chừng khi thiếu công cụ; mỗi mục in OK hoặc THIẾU.
# Mã thoát: 0 nếu mọi mục OK, 1 nếu có ít nhất một mục THIẾU.
#
# Các mục 1-4, 6, 10, 11 đã viết sẵn làm mẫu. Bạn hoàn thành các chỗ có "TODO".

# Không dùng "set -e": ta muốn chạy hết mọi mục kể cả khi một lệnh thất bại.
set -u

SO_OK=0
SO_THIEU=0

ok() {
    # $1 = tên mục, $2 = chi tiết
    printf '[OK]    %-22s %s\n' "$1" "$2"
    SO_OK=$((SO_OK + 1))
}

thieu() {
    # $1 = tên mục, $2 = cách sửa
    printf '[THIẾU] %-22s %s\n' "$1" "$2"
    SO_THIEU=$((SO_THIEU + 1))
}

todo() {
    # Mục chưa viết được tính là THIẾU, để script chưa xong không báo "sẵn sàng".
    printf '[TODO]  %-22s %s\n' "$1" "chưa viết"
    SO_THIEU=$((SO_THIEU + 1))
}

co_lenh() {
    command -v "$1" >/dev/null 2>&1
}

echo "== Kiểm tra môi trường AI Intern =="
echo

# 1. Đang chạy trong WSL?
if grep -qi microsoft /proc/version 2>/dev/null; then
    ok "WSL" "kernel: $(uname -r)"
else
    thieu "WSL" "không thấy dấu hiệu WSL trong /proc/version"
fi

# 2. Phiên bản Ubuntu
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    if [ "${ID:-}" = "ubuntu" ] && [ "${VERSION_ID:-}" = "26.04" ]; then
        ok "Ubuntu" "${PRETTY_NAME:-}"
    else
        thieu "Ubuntu" "đang là '${PRETTY_NAME:-không rõ}', sách dùng Ubuntu 24.04"
    fi
else
    thieu "Ubuntu" "không đọc được /etc/os-release"
fi

# 3. python3 >= 3.12
if co_lenh python3; then
    PY_VER=$(python3 -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])' 2>/dev/null)
    if python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 12) else 1)' 2>/dev/null; then
        ok "python3" "$PY_VER ($(command -v python3))"
    else
        thieu "python3" "phiên bản $PY_VER, cần >= 3.12"
    fi
else
    thieu "python3" "chạy: sudo apt install python3"
fi

# 4. pip
if co_lenh python3 && python3 -m pip --version >/dev/null 2>&1; then
    ok "pip" "$(python3 -m pip --version 2>/dev/null | cut -d' ' -f1-2)"
else
    thieu "pip" "chạy: sudo apt install python3-pip"
fi

# 5. venv
if co_lenh python3; then
    TMP_VENV=$(mktemp -d)
    if python3 -m venv "$TMP_VENV/venv" >/dev/null 2>&1 && "$TMP_VENV/venv/bin/python" --version >/dev/null 2>&1; then
        ok "venv" "python3 -m venv hoạt động"
    else
        thieu "venv" "chạy: sudo apt install python3-venv"
    fi
    rm -rf "$TMP_VENV"
else
    thieu "venv" "chạy: sudo apt install python3-venv"
fi

# 6. git
if co_lenh git; then
    ok "git" "$(git --version)"
else
    thieu "git" "chạy: sudo apt install git"
fi

# 7. Cấu hình git
GIT_NAME=$(git config --global user.name 2>/dev/null || true)
GIT_EMAIL=$(git config --global user.email 2>/dev/null || true)
if [ -n "$GIT_NAME" ] && [ -n "$GIT_EMAIL" ]; then
    ok "git config" "$GIT_NAME <$GIT_EMAIL>"
else
    thieu "git config" "chạy: git config --global user.name \"Tên\" && git config --global user.email \"email\""
fi

GIT_BRANCH=$(git config --global init.defaultBranch 2>/dev/null || true)
if [ "$GIT_BRANCH" = "main" ]; then
    ok "git defaultBranch" "$GIT_BRANCH"
else
    thieu "git defaultBranch" "đang là '${GIT_BRANCH:-trống}', chạy: git config --global init.defaultBranch main"
fi
# todo "git config"
# todo "git defaultBranch"

# 8. SSH tới GitHub
# TODO: nếu có lệnh ssh, chạy
#         ssh -T -o BatchMode=yes -o ConnectTimeout=8 git@github.com 2>&1
#       và lưu output vào biến. Chú ý: khi thành công, mã thoát là 1,
#       nên hãy tìm chuỗi "successfully authenticated" trong output.
#       Thất bại -> thieu "SSH GitHub" "<dòng đầu tiên của output>".
if co_lenh ssh; then
    SSH_OUT=$(ssh -T -o BatchMode=yes -o ConnectTimeout=8 git@github.com 2>&1 || true)
    if echo "$SSH_OUT" | grep -q "successfully authenticated"; then
        HI_MSG=$(echo "$SSH_OUT" | grep -oE 'Hi [^!]+!' | head -n 1)
        ok "SSH GitHub" "${HI_MSG:-successfully authenticated}"
    else
        FIRST_LINE=$(echo "$SSH_OUT" | head -n 1)
        thieu "SSH GitHub" "${FIRST_LINE:-không kết nối được GitHub}"
    fi
else
    thieu "SSH GitHub" "chạy: sudo apt install openssh-client"
fi
#todo "SSH GitHub"

# 9. GPU
NVSMI_WSL=${NVSMI_WSL:-/usr/lib/wsl/lib/nvidia-smi}
# TODO: tìm nvidia-smi trong PATH, nếu không có thì thử đường dẫn trong biến NVSMI_WSL
#       (mặc định /usr/lib/wsl/lib/nvidia-smi; test_check_env.sh đổi biến này để
#       giả lập máy không có GPU).
#       Gọi: nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
#       In tên GPU nếu đọc được.
NVSMI_CMD=""
if co_lenh nvidia-smi; then
    NVSMI_CMD="nvidia-smi"
elif [ -x "$NVSMI_WSL" ]; then
    NVSMI_CMD="$NVSMI_WSL"
fi

if [ -n "$NVSMI_CMD" ]; then
    GPU_INFO=$("$NVSMI_CMD" --query-gpu=name,memory.total --format=csv,noheader 2>/dev/null | head -n 1 || true)
    if [ -n "$GPU_INFO" ]; then
        ok "nvidia-smi" "$GPU_INFO"
    else
        thieu "nvidia-smi" "không đọc được thông tin GPU"
    fi
else
    thieu "nvidia-smi" "không tìm thấy nvidia-smi (kiểm tra driver NVIDIA trên Windows)"
fi
#todo "nvidia-smi"

# 10. VS Code
if co_lenh code; then
    ok "code" "$(command -v code)"
else
    thieu "code" "cài VS Code trên Windows (tick Add to PATH) rồi mở lại terminal"
fi

# 11. Thư mục ~/projects
if [ -d "$HOME/projects" ]; then
    ok "~/projects" "$HOME/projects"
else
    thieu "~/projects" "chạy: mkdir -p ~/projects"
fi

# 12. Dung lượng trống
# TODO: ổ ảo của WSL báo kích thước tối đa 1 TB, nên đo ổ C: của Windows:
#       nếu có thư mục /mnt/c thì đo /mnt/c, không thì đo $HOME.
#       Dùng "df -Pk <đường dẫn>" lấy cột 4 (KB còn trống) của dòng thứ 2,
#       đổi ra GB, OK nếu >= 20 GB.
DISK_PATH="$HOME"
if [ -d "/mnt/c" ]; then
    DISK_PATH="/mnt/c"
fi
DISK_KB=$(df -Pk "$DISK_PATH" 2>/dev/null | awk 'NR==2 {print $4}')
if [ -n "${DISK_KB:-}" ]; then
    DISK_GB=$(awk "BEGIN {printf \"%.1f\", $DISK_KB / 1024 / 1024}")
    IS_ENOUGH_DISK=$(awk "BEGIN {print ($DISK_GB >= 20) ? 1 : 0}")
    if [ "$IS_ENOUGH_DISK" -eq 1 ]; then
        ok "disk" "còn trống ${DISK_GB} GB tại $DISK_PATH"
    else
        thieu "disk" "chỉ còn ${DISK_GB} GB tại $DISK_PATH, cần >= 20 GB"
    fi
else
    thieu "disk" "không đo được dung lượng ổ đĩa"
fi
#todo "disk"

# 13. RAM mà WSL nhìn thấy
# TODO: đọc dòng MemTotal trong /proc/meminfo (đơn vị kB), đổi ra GB,
#       OK nếu >= 4 GB.
MEM_KB=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
if [ -n "${MEM_KB:-}" ]; then
    MEM_GB=$(awk "BEGIN {printf \"%.1f\", $MEM_KB / 1024 / 1024}")
    IS_ENOUGH_RAM=$(awk "BEGIN {print ($MEM_GB >= 4) ? 1 : 0}")
    if [ "$IS_ENOUGH_RAM" -eq 1 ]; then
        ok "RAM WSL" "${MEM_GB} GB"
    else
        thieu "RAM WSL" "chỉ có ${MEM_GB} GB, cần >= 4 GB (chỉnh .wslconfig)"
    fi
else
    thieu "RAM WSL" "không đọc được /proc/meminfo"
fi
#todo "RAM WSL"

echo
echo "Tổng kết: $SO_OK OK, $SO_THIEU THIẾU"
if [ "$SO_THIEU" -eq 0 ]; then
    echo "Môi trường sẵn sàng."
    exit 0
else
    echo "Sửa các mục THIẾU rồi chạy lại."
    exit 1
fi
