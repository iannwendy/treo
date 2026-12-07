# treo

Lệnh CLI nhẹ cho **macOS** giúp giữ MacBook thức (CPU + Wi-Fi + các tiến trình AI agent, build, download) theo đúng số giờ bạn chọn, **trong khi vẫn tắt hoàn toàn màn hình và đèn bàn phím để tiết kiệm pin**.

## Tại sao cần `treo`?

- Khi macOS rơi vào trạng thái **Sleep**, mọi tiến trình người dùng (AI agent, terminal, MCP server, kết nối API) đều bị đóng băng và ngắt mạng.
- Nhiều ứng dụng Electron dùng `NoDisplaySleepAssertion` (*Keep computer awake*), khiến màn hình sáng liên tục gây tốn pin; ngược lại khi bạn chủ động tắt/khóa màn hình, macOS có thể vẫn đưa máy vào Idle Sleep sau `pmset sleep` (mặc định thường chỉ 1 phút).
- `treo` dùng trực tiếp **`caffeinate -i`** (`PreventUserIdleSystemSleep`) chạy nền độc lập với Terminal, sau đó gọi `pmset displaysleepnow` để tắt màn hình và đèn bàn phím ngay lập tức — giữ máy chạy ổn định mà vẫn tiết kiệm pin tối đa.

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

Gỡ cài đặt:

```bash
./uninstall.sh
```

## Cách dùng

```bash
# Giữ máy thức 3 tiếng rồi tự tắt màn hình sau 1.5 giây
treo 3

# Giữ máy thức 6 tiếng rồi tự tắt màn hình
treo 6

# Hỗ trợ số thập phân (cả dấu chấm và dấu phẩy) & đơn vị h/m/s
treo 0.5
treo 1,5
treo 45m
treo 1h30m

# Chỉ bật giữ thức, KHÔNG tự tắt màn hình ngay (tự ấn Touch ID để khóa khi cần)
treo 6 -n
treo 6 --no-off

# Tùy chỉnh độ trễ tắt màn hình (giây)
treo 3 --delay 3

# Kiểm tra trạng thái, thời gian còn lại & mức pin
treo
treo status

# Hủy treo sớm, trả máy về chế độ tự ngủ bình thường
treo stop
treo 0
```

## Các cơ chế an toàn & chống bug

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
