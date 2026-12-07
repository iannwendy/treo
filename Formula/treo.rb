class Treo < Formula
  desc "Keep macOS awake with Low Power Mode, display sleep, battery guard, and task tracking"
  homepage "https://github.com/iannwendy/treo"
  url "https://github.com/iannwendy/treo/archive/refs/tags/v2.0.0.tar.gz"
  head "https://github.com/iannwendy/treo.git", branch: "main"
  license "MIT"

  depends_on :macos

  def install
    bin.install "bin/treo"
    zsh_completion.install "completions/_treo"
  end

  def caveats
    <<~EOS
      Để tự động bật/tắt Low Power Mode không cần chạm Touch ID mỗi lần gõ `treo`,
      hãy chạy 1 lần:
        treo setup-lowpower

      Các tích hợp bổ sung (Raycast Script Commands, SwiftBar plugin) có sẵn tại:
        https://github.com/iannwendy/treo
    EOS
  end

  test do
    assert_match "treo ", shell_output("#{bin}/treo --version")
    assert_match "treo <thời_lượng>", shell_output("#{bin}/treo --help")
  end
end
