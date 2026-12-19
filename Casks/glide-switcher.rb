cask "glide-switcher" do
  version "1.13"
  sha256 "0773f1f4d1230ba98de909f558132bc0d2424d00a42a4c60e90aec478ecb9045"

  url "https://github.com/VensanDrot/Glide/releases/download/v#{version}/Glide-#{version}-arm64.dmg"
  name "Glide"
  desc "Window switcher with thumbnail previews and customizable shortcuts"
  homepage "https://github.com/VensanDrot/Glide"

  depends_on arch: :arm64
  depends_on macos: ">= :sonoma"

  app "Glide.app"

  caveats <<~EOS
    Glide is ad hoc signed and has not been notarized by Apple.
    macOS may block launch. See the project README for source build instructions.
  EOS
end
