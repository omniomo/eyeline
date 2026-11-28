import SwiftUI

// MARK: - 画面：录什么
//
// 底栏上一个按钮（现在录什么的图标）；点开是一块玻璃：四张小画——人像 / 屏幕（带不带人像两个小样）/ 只录声音 / 不录制，
// 按播放不再问，直接照这里录；选过的会记住。默认「屏幕 + 人像」，横屏。
// 录屏幕时：录整块屏幕（设置里可以改成放映时只录幻灯片）；圆框人像是屏幕上的一个圆，拖到哪录到哪（见 CameraBubble）。

extension RecordLayout {
    var title: String {
        switch self {
        case .camera: return String(localized: "Camera")
        case .screen: return String(localized: "Screen")
        case .both: return String(localized: "Screen + camera")
        case .audio: return String(localized: "Audio only")
        }
    }

    var symbol: String {
        switch self {
        case .camera: return "video"
        case .screen: return "macwindow"
        case .both: return "rectangle.inset.bottomright.filled"
        case .audio: return "waveform"
        }
    }
}

/// 底栏上的按钮：现在录什么的图标，鼠标停上去冒出名字，点一下打开面板。提词时不能改。
struct ShotButton: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    let disabled: Bool
    @State private var hovering = false
    @State private var tip = false
    @State private var tipTask: Task<Void, Never>?

    var body: some View {
        let shot = model.shot
        let title = shot?.title ?? String(localized: "Don't record")
        Button {
            withAnimation(.omoOut(0.28)) { model.showingShots.toggle() }
        } label: {
            Image(systemName: shot?.symbol ?? "video.slash")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(model.showingShots ? Paper.accent
                                 : shot == nil ? (hovering ? Paper.gray : Paper.fog)
                                 : (hovering ? Paper.ink : Paper.charcoal))
                .symbolReplaceTransition()
                .frame(width: 32, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
        .onHover { inside in
            hovering = inside && !disabled
            tipTask?.cancel()
            if inside {
                tipTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: hoverTipDelay)
                    if !Task.isCancelled { tip = true }
                }
            } else {
                tip = false
            }
        }
        .overlay(alignment: .top) {
            if tip && !model.showingShots {
                HoverTip(text: title)
                    .fixedSize()
                    .offset(y: -38)
                    .transition(.opacity.combined(with: .offset(y: 3)))
            }
        }
        .animation(.omoOut(0.18), value: tip)
        .accessibilityLabel(title)
    }
}

/// 打开的面板：四张小画——人像 / 屏幕 / 只录声音 / 不录制，一眼就能挑。屏幕那张里并排两个小样：
/// 只录屏幕、带上圆框人像，点哪个小样就录哪个，不用再多一行开关；点卡片别的地方是带人像的。
/// 挑完蓝框先挪过去，面板再收起。
struct ShotPanel: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    let close: () -> Void

    enum Group: Hashable { case camera, screen, audio, none }

    static func group(of layout: RecordLayout?) -> Group {
        switch layout {
        case .camera?: return .camera
        case .screen?, .both?: return .screen
        case .audio?: return .audio
        case nil: return .none
        }
    }

    var body: some View {
        let shot = model.shot
        let current = ShotPanel.group(of: shot)
        HStack(spacing: 6) {
            ForEach([Group.camera, .screen, .audio, .none], id: \.self) { group in
                ShotCard(title: title(group), variants: variants(group), chosen: shot,
                         selected: group == current, fallback: representative(group, shot: shot), pick: pick)
            }
        }
        .padding(8)
        .glass(cornerRadius: 22)
        .fixedSize()
    }

    private func pick(_ layout: RecordLayout?) {
        withAnimation(.omoOut(0.3)) { model.setShot(layout) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { close() }
    }

    private func variants(_ group: Group) -> [ShotVariant] {
        switch group {
        case .camera: return [ShotVariant(layout: .camera, name: title(group))]
        case .screen: return [ShotVariant(layout: .screen, name: String(localized: "Screen only")),
                              ShotVariant(layout: .both, name: String(localized: "With camera bubble"))]
        case .audio: return [ShotVariant(layout: .audio, name: title(group))]
        case .none: return [ShotVariant(layout: nil, name: title(group))]
        }
    }

    /// 点这一张（不是点在小样上）录哪个：屏幕那张是带人像的。
    private func representative(_ group: Group, shot: RecordLayout?) -> RecordLayout? {
        switch group {
        case .camera: return .camera
        case .screen: return .both
        case .audio: return .audio
        case .none: return nil
        }
    }

    private func title(_ group: Group) -> String {
        switch group {
        case .camera: return String(localized: "Camera")
        case .screen: return String(localized: "Screen")
        case .audio: return String(localized: "Audio only")
        case .none: return String(localized: "Don't record")
        }
    }
}

struct ShotVariant {
    let layout: RecordLayout?
    let name: String
}

/// 一张卡片：上面一块白底小画，下面名字。只有一种的整张就是一个按钮；有两种的白底里并排两个小样，各是一个按钮。
/// 鼠标停在小样上，下面的名字马上换成那一种的（「只录屏幕」「带上人像」），挪开再换回来；不另外冒一块提示，免得压着卡片的边。
private struct ShotCard: View {
    let title: String
    let variants: [ShotVariant]
    let chosen: RecordLayout?
    let selected: Bool
    let fallback: RecordLayout?
    let pick: (RecordLayout?) -> Void
    @State private var hovering = false
    /// 鼠标停在哪个小样上。
    @State private var hoveredVariant: Int?

    var body: some View {
        if variants.count == 1 {
            Button { pick(variants[0].layout) } label: { card }
                .buttonStyle(PressStyle())
                .accessibilityLabel(title)
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            // 小样自己是按钮，点在它们上面不会再走到这里
            card
                .onTapGesture { pick(fallback) }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(title)
        }
    }

    private var card: some View {
        VStack(spacing: 9) {
            art
                .frame(width: 108, height: 72)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.85)))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(selected ? Paper.blue.opacity(0.8) : Color.black.opacity(0.06), lineWidth: selected ? 2 : 0.5)
                )
            Text(hoveredVariant.map { variants[$0].name } ?? title)
                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? Paper.ink : Paper.charcoal)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(width: 108)
                .contentTransition(.opacity)
                .animation(.omoOut(0.15), value: hoveredVariant)
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(hovering && !selected ? 0.04 : 0))
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }

    @ViewBuilder private var art: some View {
        if variants.count == 1 {
            ShotArt(layout: variants[0].layout)
        } else {
            HStack(spacing: 4) {
                ForEach(variants.indices, id: \.self) { i in
                    let variant = variants[i]
                    ShotChoice(variant: variant, chosen: selected && variant.layout == chosen,
                               dimmed: selected && variant.layout != chosen,
                               hover: { inside in
                                   if inside { hoveredVariant = i } else if hoveredVariant == i { hoveredVariant = nil }
                               }) { pick(variant.layout) }
                }
            }
        }
    }
}

/// 卡片里的一个小样：选着的垫一块淡蓝底，同一张里没选的那个淡一点；鼠标停上去，卡片的名字换成它的（hover）。
private struct ShotChoice: View {
    let variant: ShotVariant
    let chosen: Bool
    let dimmed: Bool
    let hover: (Bool) -> Void
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ShotArt(layout: variant.layout, size: CGSize(width: 40, height: 23))
                .opacity(dimmed && !hovering ? 0.45 : 1)
                .padding(4)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(chosen ? Paper.blue.opacity(0.16) : Color.black.opacity(hovering ? 0.05 : 0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .onHover { inside in
            hovering = inside
            hover(inside)
        }
        .accessibilityLabel(variant.name)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// 一张小画：录出来的样子（横屏），屏幕、人各在哪。
struct ShotArt: View {
    let layout: RecordLayout?
    /// 不给就是卡片里的大小；卡片里并排两个小样时给小一号
    var size: CGSize? = nil

    var body: some View {
        let size = self.size ?? CGSize(width: 92, height: 52)
        let small = size.height < 40
        let corner: CGFloat = small ? 3.5 : 5
        if let layout {
            content(layout, size)
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.black.opacity(0.1), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.08), radius: small ? 2 : 3, y: 1)
        } else {
            Image(systemName: "video.slash")
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(Paper.fog)
        }
    }

    @ViewBuilder private func content(_ layout: RecordLayout, _ size: CGSize) -> some View {
        switch layout {
        case .camera:
            MiniPerson()
        case .screen:
            MiniScreen()
        case .both:
            let d = (size.height * (size.height < 40 ? 0.5 : 0.42)).rounded()
            ZStack(alignment: .bottomTrailing) {
                MiniScreen()
                MiniPerson()
                    .frame(width: d, height: d)
                    .clipShape(Circle())
                    .padding(1.2)
                    .background(Circle().fill(.white))
                    .shadow(color: .black.opacity(0.18), radius: 1.5, y: 0.5)
                    .padding(size.height * 0.08)
            }
        case .audio:
            MiniWave()
        }
    }
}

/// 小画里的声音：浅色底上一排高高低低的竖条。
private struct MiniWave: View {
    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width, h = geometry.size.height
            let bars: [CGFloat] = [0.18, 0.34, 0.56, 0.4, 0.72, 0.5, 0.3, 0.62, 0.84, 0.52, 0.36, 0.6, 0.42, 0.24, 0.14]
            ZStack {
                LinearGradient(colors: [Color(rgb: 0xE6EFFA), Color(rgb: 0xF3EEF7)], startPoint: .topLeading, endPoint: .bottomTrailing)
                HStack(spacing: w * 0.022) {
                    ForEach(bars.indices, id: \.self) { i in
                        Capsule().fill(Paper.accent.opacity(0.85)).frame(width: w * 0.03, height: max(2, h * 0.7 * bars[i]))
                    }
                }
            }
        }
    }
}

/// 小画里的屏幕：顶上一条菜单栏，中间一个窗口（三个小圆点、几行字）。
private struct MiniScreen: View {
    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width, h = geometry.size.height
            ZStack(alignment: .topLeading) {
                Color(rgb: 0xEEF1F6)
                Rectangle().fill(Color.white.opacity(0.75)).frame(width: w, height: max(2, h * 0.07))
                VStack(alignment: .leading, spacing: h * 0.07) {
                    HStack(spacing: max(1, w * 0.012)) {
                        ForEach(0..<3, id: \.self) { _ in
                            Circle().fill(Paper.fog.opacity(0.7)).frame(width: max(1.5, w * 0.022), height: max(1.5, w * 0.022))
                        }
                    }
                    Capsule().fill(Paper.ink.opacity(0.7)).frame(width: w * 0.3, height: max(1.5, h * 0.07))
                    Capsule().fill(Paper.fog.opacity(0.6)).frame(width: w * 0.42, height: max(1.2, h * 0.045))
                    Capsule().fill(Paper.fog.opacity(0.6)).frame(width: w * 0.34, height: max(1.2, h * 0.045))
                }
                .padding(.leading, w * 0.06)
                .padding(.top, h * 0.07)
                .frame(width: w * 0.78, height: h * 0.7, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: max(1, w * 0.025), style: .continuous).fill(.white)
                    .shadow(color: .black.opacity(0.08), radius: 1, y: 0.5))
                .offset(x: w * 0.11, y: h * 0.18)
            }
        }
    }
}

/// 小画里的人：一块柔和的底色，一个头和肩膀。
private struct MiniPerson: View {
    var body: some View {
        GeometryReader { geometry in
            let s = min(geometry.size.width, geometry.size.height)
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(rgb: 0xD6E5F5), Color(rgb: 0xF3E1D4)], startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(spacing: s * 0.05) {
                    Circle().frame(width: s * 0.3, height: s * 0.3)
                    UnevenRoundedRectangle(topLeadingRadius: s * 0.3, topTrailingRadius: s * 0.3, style: .continuous)
                        .frame(width: s * 0.64, height: s * 0.24)
                }
                .foregroundStyle(Color.white.opacity(0.94))
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

/// 打开的画面面板：浮在按钮上面（右边和按钮差不多对齐），点外面收起。
struct ShotsOverlay: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    let anchor: Anchor<CGRect>

    var body: some View {
        GeometryReader { geometry in
            let rect = geometry[anchor]
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .shieldsTextCursor("shots")
                ShotPanel(model: model, prefs: prefs, close: close)
                    .frame(width: min(geometry.size.width - 8, max(rect.maxX + 110, 600)),
                           height: max(0, rect.minY - 10), alignment: .bottomTrailing)
                    .transition(.scale(scale: 0.96, anchor: .bottomTrailing).combined(with: .opacity))
            }
        }
    }

    private func close() {
        withAnimation(.omoOut(0.22)) { model.showingShots = false }
    }
}
