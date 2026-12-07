# treo

Lệnh CLI nhẹ cho **macOS** giúp giữ MacBook thức (CPU + Wi-Fi + các tiến trình AI agent, build, download) theo đúng số giờ bạn chọn, **tự động chuyển sang Low Power Mode và tắt hoàn toàn màn hình + đèn bàn phím để tiết kiệm pin tối đa**.

## Tại sao cần `treo`?

- Khi macOS rơi vào trạng thái **Sleep**, mọi tiến trình người dùng (AI agent, terminal, MCP server, kết nối API) đều bị đóng băng và ngắt mạng.
- Nhiều ứng dụng Electron dùng `NoDisplaySleepAssertion` (*Keep computer awake*), khiến màn hình sáng liên tục gây tốn pin; ngược lại khi bạn chủ động tắt/khóa màn hình, macOS có thể vẫn đưa máy vào Idle Sleep sau `pmset sleep` (mặc định thường chỉ 1 phút).
- `treo` tự bật **Low Power Mode** (`pmset -a lowpowermode 1`), chạy nền **`caffeinate -i`** (`PreventUserIdleSystemSleep`) độc lập với Terminal, rồi gọi `pmset displaysleepnow` để tắt màn hình & đèn bàn phím ngay lập tức.

## Cài đặt

```bash
git clone https://github.com/iannwendy/treo.git
cd treo
./install.sh
```

Mặc định `./install.sh` tạo symlink tại `~/.local/bin/treo` (chỉ cần `git pull` để cập nhật). Nếu muốn sao chép file độc lập:

```bash
./install.sh --copy
```

**(Khuyến nghị — chạy 1 lần)** Cài rule `sudoers` giới hạn chặt chỉ cho lệnh `pmset lowpowermode` để bật Low Power Mode tự động mà không cần chạm Touch ID mỗi lần gõ `treo`:

```bash
treo setup-lowpower
```

Gỡ rule sudoers / gỡ cài đặt:

```bash
treo remove-lowpower
./uninstall.sh
```

## Cách dùng

```bash
# Bật Low Power Mode + giữ máy thức 3 tiếng rồi tự tắt màn hình sau 1.5 giây
treo 3

# Bật Low Power Mode + giữ máy thức 6 tiếng rồi tự tắt màn hình
treo 6

# Hỗ trợ số thập phân (cả dấu chấm và dấu phẩy) & đơn vị h/m/s
treo 0.5
treo 1,5
treo 45m
treo 1h30m

# Chỉ bật Low Power + giữ thức, KHÔNG tự tắt màn hình ngay
treo 6 -n
treo 6 --no-off

# Treo máy nhưng giữ nguyên chế độ hiệu năng hiện tại (không bật Low Power Mode)
treo 2 -L
treo 2 --no-low-power

# Tùy chỉnh độ trễ tắt màn hình (giây)
treo 3 --delay 3

# Kiểm tra trạng thái, thời gian còn lại, pin & chế độ nguồn
treo
treo status

# Hủy treo sớm (vẫn giữ nguyên Low Power Mode hiện tại)
treo stop
treo 0
```

## Các cơ chế an toàn & chống bug

- **Tự bật Low Power Mode an toàn theo nguyên tắc tối thiểu quyền:** `treo setup-lowpower` kiểm tra cú pháp bằng `visudo -cf` trước khi cài `/etc/sudoers.d/treo-lowpower` (quyền `0440`, chỉ mở đúng 6 lệnh `pmset -[a|b|c] lowpowermode [0|1]`). Nếu chưa cài rule, tự fallback sang `sudo` (Touch ID) hoặc cảnh báo nhẹ mà không làm gián đoạn `caffeinate`.
- **Tương thích Bash 3.2 mặc định trên macOS & locale tiếng Việt:** không phụ thuộc Homebrew/GNU coreutils; ép `LC_ALL=C` khi tính toán số thập phân và `sleep` để không lỗi khi máy đặt `LC_NUMERIC=vi_VN.UTF-8`.
- **Chạy nền không treo pipe/subshell:** tách hoàn toàn stdin/stdout/stderr (`0</dev/null 1>/dev/null 2>&1`) và `disown`, đóng cửa sổ Terminal vẫn giữ thức và gọi trong `$(...)` không bị treo chờ EOF.
- **Khóa đồng thời & ghi trạng thái nguyên tử:** dùng lock directory có tự hồi phục stale lock và ghi file state qua `mktemp` + `mv`.
- **Chống kill nhầm PID khi OS tái sử dụng PID:** trước khi dừng tiến trình cũ, luôn kiểm tra đủ UID người dùng, tên tiến trình `caffeinate` và tham số `-i -t <seconds>`.
- **Hủy sạch khi nhấn `Ctrl+C` lúc đếm ngược:** nếu bạn đổi ý và nhấn `Ctrl+C` trong 1.5 giây trước khi tắt màn hình, `treo` lập tức dừng tiến trình `caffeinate` vừa tạo, không để rò rỉ tiến trình nền.
- **Cảnh báo thông minh:** tự cảnh báo khi pin thấp hoặc khi có ứng dụng (như Antigravity) đang giữ `NoDisplaySleepAssertion`.

## Lưu ý khi sử dụng trên MacBook

- **Giữ nắp máy mở:** khi dùng pin, gập nắp MacBook luôn ép `Clamshell Sleep` bất chấp `caffeinate -i`.
- **Pin tới hạn:** khi pin tụt xuống ngưỡng nguy hiểm, macOS sẽ bắt buộc ngủ để bảo vệ dữ liệu — nên cắm sạc nếu treo qua đêm.
- **Tắt màn hình kèm khóa máy:** nếu macOS bật *Require password immediately after screen saver begins or display is turned off*, `pmset displaysleepnow` sẽ tự khóa màn hình ngay lập tức.

## Chạy kiểm thử

```bash
./tests/test_treo.sh
```

## Giấy phép

[MIT](LICENSE)
