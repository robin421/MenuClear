cask "menuclear" do
  version "1.0.0-beta.1"
  sha256 :no_check # Replace with `shasum -a 256 MenuClear-1.0.0-beta.1.dmg` on release

  url "https://github.com/menuclear/menuclear/releases/download/v#{version}/MenuClear-#{version}.dmg"
  name "MenuClear"
  desc "Zero-Screen-Recording native macOS menu bar manager with Liquid Glass Floating Bar"
  homepage "https://menuclear.app/"

  depends_on macos: ">= :sequoia"

  app "MenuClear.app"

  zap trash: [
    "~/Library/Application Support/MenuClear",
    "~/Library/Preferences/com.menuclear.app.plist",
  ]
end
