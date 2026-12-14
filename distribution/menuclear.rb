cask "menuclear" do
  version "1.0.0-beta.1"
  sha256 "5e755c9df68bd323d340ffd14da4494aca7413e5283e5153f2c348f610d8d94f"

  url "https://github.com/robin421/MenuClear/releases/download/v#{version}/MenuClear-#{version}.dmg"
  name "MenuClear"
  desc "Zero-Screen-Recording native macOS menu bar manager with Liquid Glass Floating Drawer"
  homepage "https://github.com/robin421/MenuClear"

  depends_on macos: ">= :sequoia"

  app "MenuClear.app"

  zap trash: [
    "~/Library/Application Support/MenuClear",
    "~/Library/Preferences/com.menuclear.app.plist",
  ]
end
