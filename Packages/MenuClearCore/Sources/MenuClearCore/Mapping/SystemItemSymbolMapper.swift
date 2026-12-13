import Foundation

public enum SystemItemSymbolMapper {
    public static func symbolName(for item: MenuBarItemDescriptor) -> String? {
        guard item.isSystemItem else { return nil }

        let id = (item.axIdentifier ?? "").lowercased()
        let bundle = (item.bundleIdentifier ?? "").lowercased()
        let text = "\(item.appName) \(item.itemTitle ?? "") \(id)".lowercased()

        if id.contains("wifi") || text.contains("wi-fi") || text.contains("wi‑fi") || text.contains("wifi") {
            return "wifi"
        }
        if id.contains("bluetooth") || text.contains("bluetooth") || text.contains("蓝牙") || text.contains("ブルートゥース") || text.contains("블루투스") {
            return "dot.radiowaves.left.and.right"
        }
        if id.contains("battery") || text.contains("battery") || text.contains("电池") || text.contains("バッテリー") || text.contains("배터리") {
            return "battery.100"
        }
        if id.contains("sound") || id.contains("audio") || text.contains("sound") || text.contains("声音") || text.contains("サウンド") || text.contains("사운드") {
            return "speaker.wave.2"
        }
        if id.contains("focus") || text.contains("focus") || text.contains("专注") || text.contains("集中") || text.contains("집중") {
            return "moon.fill"
        }
        if id.contains("display") || id.contains("mirror") || id.contains("screenmirroring") || text.contains("mirroring") || text.contains("镜像") || text.contains("ミラーリング") || text.contains("미러링") {
            return "rectangle.on.rectangle"
        }
        if id.contains("airdrop") || text.contains("airdrop") || text.contains("隔空投送") {
            return "airplayaudio"
        }
        if id.contains("clock") || text.contains("clock") || text.contains("时钟") || text.contains("時計") || text.contains("시계") {
            return "clock"
        }
        if id.contains("vpn") || text.contains("vpn") {
            return "lock.shield"
        }
        if id.contains("textinput") || bundle.contains("textinputmenuagent") || text.contains("input source") || text.contains("输入法") {
            return "globe"
        }
        if bundle.contains("spotlight") || text.contains("spotlight") || text.contains("聚焦") {
            return "magnifyingglass"
        }
        if id.contains("timemachine") || text.contains("time machine") || text.contains("时间机器") {
            return "clock.arrow.circlepath"
        }
        if bundle.contains("passwords") || text.contains("passwords") || text.contains("密码") {
            return "key.fill"
        }
        if id.contains("siri") || text.contains("siri") {
            return "sparkles"
        }
        if id.contains("controlcenter") || id.contains("bentobox") || text.contains("control center") || text.contains("控制中心") || text.contains("コントロールセンター") || text.contains("제어 센터") {
            return "switch.2"
        }

        return "menubar.rectangle"
    }
}
