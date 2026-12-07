# treo

[![CI](https://github.com/iannwendy/treo/actions/workflows/ci.yml/badge.svg)](https://github.com/iannwendy/treo/actions/workflows/ci.yml)

Lệnh CLI nhẹ cho **macOS** giúp giữ MacBook thức (CPU + Wi-Fi + các tiến trình AI agent, build, download) mà vẫn **tự động chuyển sang Low Power Mode, tắt hoàn toàn màn hình & đèn bàn phím, bảo vệ pin theo ngưỡng và ghi nhật ký hao pin thực tế**.

## Tính năng chính (v2.0.0)

- **Treo theo thời lượng linh hoạt:** `treo 3`, `treo 6`, `treo 0.5`, `treo 1,5` (dấu phẩy tiếng Việt), `treo 45m`, `treo 1h30m`.
- **Hẹn theo mốc giờ cụ thể:** `treo 23:30` hoặc `treo --until 07:00` (nếu đã qua giờ hôm nay tự tính sang ngày mai).
- **Gia hạn tức thì:** `treo +1`, `treo +30m` cộng thêm thời gian trực tiếp vào phiên đang chạy.
- **Tự bật Low Power Mode & chuyển nhanh:** Mặc định bật `pmset -a lowpowermode 1` (không cần chạm Touch ID sau 1 lần chạy `treo setup-lowpower`), kèm `treo lowpower on | off | status`, cờ bỏ qua `-L / --no-low-power`, và cờ tự khôi phục `-r / --restore-power`.
- **Ngưỡng bảo vệ pin (`-b / --min-battery <%>`):** Watchdog nền tự dừng `caffeinate` để macOS vào Sleep êm ái khi pin tụt xuống `<= <%>` (kèm macOS Notification).
- **Bám theo tiến trình hoặc lệnh:** `treo --pid <PID>` hoặc `treo -- <lệnh...>` (giữ nguyên exit code, xong việc tự thả máy ngủ).
- **Tắt tiếng loa tạm thời (`-m / --mute`):** Tắt loa khi treo và tự mở lại đúng trạng thái ban đầu khi kết thúc.
- **Lịch sử & thống kê hao pin (`treo log`):** Theo dõi giờ chạy, pin đầu → pin cuối và tốc độ hao pin thực tế (`%/h`).
- **Tích hợp sẵn hệ sinh thái macOS:** Zsh Tab-completion (`completions/_treo`), Raycast Script Commands (`integrations/raycast/`), SwiftBar/xbar Menu Bar plugin (`integrations/swiftbar/treo.10s.sh`), và Homebrew Formula (`Formula/treo.rb`).

---

## Cài đặt

### Cách 1: Từ GitHub (khuyến nghị)

```bash
git clone https://github.com/iannwendy/treo.git
cd treo
./install.sh
```

Mặc định `./install.sh` tạo symlink tại `~/.local/bin/treo` và cài Zsh completion tại `~/.local/share/zsh/site-functions/_treo`. Dùng `./install.sh --copy` nếu muốn sao chép độc lập.

### Cách 2: Qua Homebrew (từ repo hoặc tap)

```bash
brew install --HEAD https://raw.githubusercontent.com/iannwendy/treo/main/Formula/treo.rb
```

### Cấp quyền bật/tắt Low Power Mode không cần Touch ID (chạy 1 lần)

```bash
treo setup-lowpower
```

Rule `/etc/sudoers.d/treo-lowpower` được kiểm tra bằng `visudo -cf`, quyền `0440`, và chỉ mở đúng 6 lệnh `pmset -[a|b|c] lowpowermode [0|1]`. Gỡ bất cứ lúc nào bằng `treo remove-lowpower`.

---

## Cách dùng

```bash
# Treo 3 tiếng / 6 tiếng (tự bật Low Power Mode + tắt màn hình sau 1.5s)
treo 3
treo 6

# Treo 6 tiếng + bảo vệ pin >= 15% + tắt tiếng loa
treo 6 -b 15 -m

# Treo đến 07:00 sáng (tự dừng nếu pin <= 20%)
treo 07:00 -b 20
treo --until 23:30

# Gia hạn thêm 1 tiếng hoặc 30 phút cho phiên đang chạy
treo +1
treo +30m

# Chỉ giữ thức, không tự tắt màn hình ngay
treo 6 -n

# Giữ nguyên chế độ hiệu năng hiện tại (không bật Low Power)
treo 2 -L

# Tự khôi phục chế độ nguồn cũ khi hết giờ / treo stop
treo 3 -r

# Bám theo 1 tiến trình hoặc bọc trực tiếp 1 lệnh
treo --pid 12345
treo -- npm run build
treo --off -- python3 train.py

# Bật/tắt nhanh Low Power Mode
treo lowpower off
treo lowpower on
treo lowpower status

# Xem trạng thái, lịch sử hao pin, hoặc dừng sớm
treo
treo status
treo log
treo log 20
treo log clear
treo stop
```

---

## Tích hợp Zsh, Raycast & SwiftBar

### Zsh Tab-completion
Thêm dòng sau vào `~/.zshrc` (nếu chưa có) rồi mở lại Terminal:

```zsh
fpath=("$HOME/.local/share/zsh/site-functions" $fpath)
autoload -Uz compinit && compinit
```

### Raycast Script Commands
Trong **Raycast → Settings → Extensions → Script Commands → Add Directories**, chọn thư mục `integrations/raycast/` của repo. Bạn sẽ có ngay 4 lệnh:
- `Treo 3 giờ` (`treo 3 --min-battery 15`)
- `Treo (Tùy chỉnh)` (nhập `6`, `1h30m`, `23:30`, `+1`, kèm ngưỡng pin tùy chọn)
- `Trạng thái treo` (hiển thị inline tự làm mới mỗi phút)
- `Dừng treo`

### SwiftBar / xbar (Menu Bar)
Symlink file [integrations/swiftbar/treo.10s.sh](integrations/swiftbar/treo.10s.sh) vào thư mục plugins của SwiftBar để hiện đồng hồ đếm ngược (`☕ 2h15m`) kèm menu gia hạn `+30m` / `+1h`, dừng treo và bật/tắt Low Power Mode ngay trên thanh Menu Bar.

---

## Các cơ chế an toàn & chống bug

- **Watchdog tiết kiệm pin tuyệt đối:** Khi không đặt `--min-battery`, watchdog ngủ đúng 1 lần tới thời điểm hết giờ (0 wakeup dư); khi bị `treo stop` hủy sớm, lập tức dừng cả tiến trình `sleep` con để không để lại tiến trình mồ côi.
- **Tương thích Bash 3.2 mặc định trên macOS & locale tiếng Việt:** Không phụ thuộc GNU coreutils; ép `LC_ALL=C` khi tính toán số thập phân và `sleep`.
- **Khóa đồng thời & ghi state nguyên tử:** Dùng lock directory tự phục hồi stale lock và ghi state qua `mktemp` + `mv`.
- **Chống kill nhầm PID:** Xác minh đủ UID, tên tiến trình `caffeinate` và đúng cờ `-i` + `-t` / `-w` trước khi gửi tín hiệu.
- **Rollback sạch khi `Ctrl+C` lúc đếm ngược** và tự dọn sạch tài nguyên kể cả khi `treo -- <lệnh>` bị ngắt giữa chừng.

## Lưu ý trên MacBook

- **Giữ nắp máy mở:** Khi dùng pin, gập nắp MacBook luôn ép `Clamshell Sleep` bất chấp `caffeinate -i`.
- **Tắt màn hình kèm khóa máy:** Nếu macOS bật *Require password immediately after screen saver begins or display is turned off*, `pmset displaysleepnow` sẽ tự khóa màn hình ngay lập tức.

## Chạy kiểm thử

```bash
./tests/test_treo.sh
```

## Giấy phép

[MIT](LICENSE)
