import AppKit
import AVFoundation

// MARK: - 镜子：录人像时看看自己
//
// 只录摄像头的时候，屏幕上没有别的地方看得见自己：不知道离镜头多近、在不在画面中间。
// 所以按播放以后镜头先开（还不录），提词条正下方、摄像头底下浮出一面小镜子：就是录出来的画面（16:9），
// 左右翻过来，跟照镜子一样。下面倒数 3 秒，正好挪一挪。倒数完开始录，镜子缩小一点，还在摄像头底下，
// 录的时候瞄一眼也不怎么偏离镜头。录完、不录了就收起。
// 它不会录进视频（录的是摄像头）。可以拖开；点它不会把 Eyeline 叫到前面来。

final class CameraMirror {
    private var panel: MirrorPanel?

    /// 倒数时大一点，看得清；录的时候小一点，不抢眼。
    static let large = CGSize(width: 320, height: 180)
    static let small = CGSize(width: 208, height: 117)

    /// 镜子的窗口（测试时画出来看）。
    var window: NSWindow? { panel }

    /// 镜子在屏幕上的位置（不算四周的阴影），没出来是 nil。
    var frame: CGRect? { panel.flatMap { $0.isVisible ? $0.mirrorFrame : nil } }

    /// 放在 top（提词条的底边）下面一点，横向对着 centerX（摄像头）。fake：测试时不开镜头，画一块渐变。
    func show(session: AVCaptureSession, fake: Bool, centerX: CGFloat, top: CGFloat) {
        let panel = self.panel ?? MirrorPanel(session: session, fake: fake)
        self.panel = panel
        let size = CameraMirror.large
        panel.place(CGRect(x: (centerX - size.width / 2).rounded(), y: (top - 12 - size.height).rounded(),
                           width: size.width, height: size.height))
        panel.mirrorView.flip()
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panel.animator().alphaValue = 1
        }
        Log.info("mirror: show at \(Int(panel.mirrorFrame.minX)),\(Int(panel.mirrorFrame.minY)) \(Int(size.width))x\(Int(size.height))")
    }

    /// 镜头真的开起来以后再翻一次（之前还没有画面的连接）。
    func cameraStarted() { panel?.mirrorView.flip() }

    /// 开始录了：缩小一点，上边和正中不动（拖开过就在拖到的地方缩）。
    func shrink() {
        guard let panel, panel.isVisible else { return }
        let old = panel.mirrorFrame
        let size = CameraMirror.small
        panel.place(CGRect(x: (old.midX - size.width / 2).rounded(), y: old.maxY - size.height, width: size.width, height: size.height),
                    animate: true)
    }

    func hide() {
        guard let panel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: {
            panel.orderOut(nil)
        })
    }
}

private final class MirrorPanel: NSPanel {
    let mirrorView: MirrorView
    static let margin: CGFloat = 18

    init(session: AVCaptureSession, fake: Bool) {
        mirrorView = MirrorView(session: session, fake: fake)
        super.init(contentRect: NSRect(x: 0, y: 0, width: 320, height: 180), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        contentView = mirrorView
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    var mirrorFrame: CGRect { frame.insetBy(dx: MirrorPanel.margin, dy: MirrorPanel.margin) }

    func place(_ rect: CGRect, animate: Bool = false) {
        setFrame(rect.insetBy(dx: -MirrorPanel.margin, dy: -MirrorPanel.margin), display: true, animate: animate)
    }
}

/// 镜子：阴影、一圈白边、镜头的画面（铺满，和录出来的一样裁）。
private final class MirrorView: NSView {
    private let shade = CALayer()
    private let ring = CALayer()
    private let face: CALayer

    init(session: AVCaptureSession, fake: Bool) {
        if fake {
            let gradient = CAGradientLayer()
            gradient.colors = [NSColor(srgbRed: 0.29, green: 0.66, blue: 1, alpha: 1).cgColor,
                               NSColor(srgbRed: 0.95, green: 0.55, blue: 0.35, alpha: 1).cgColor]
            gradient.startPoint = CGPoint(x: 0, y: 0)
            gradient.endPoint = CGPoint(x: 1, y: 1)
            face = gradient
        } else {
            let preview = AVCaptureVideoPreviewLayer(session: session)
            preview.videoGravity = .resizeAspectFill
            preview.backgroundColor = NSColor(white: 0.12, alpha: 1).cgColor
            face = preview
        }
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = .clear
        shade.shadowColor = NSColor.black.cgColor
        shade.shadowOpacity = 0.26
        shade.shadowRadius = 10
        shade.shadowOffset = CGSize(width: 0, height: -3)
        ring.backgroundColor = NSColor.white.cgColor
        face.masksToBounds = true
        layer?.addSublayer(shade)
        layer?.addSublayer(ring)
        layer?.addSublayer(face)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// 左右翻过来，跟照镜子一样（录出来的不翻）。
    func flip() {
        guard let connection = (face as? AVCaptureVideoPreviewLayer)?.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = true
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let inner = bounds.insetBy(dx: MirrorPanel.margin, dy: MirrorPanel.margin)
        let border: CGFloat = 3
        let outer = inner.insetBy(dx: -border, dy: -border)
        let radius: CGFloat = 12
        ring.frame = outer
        ring.cornerRadius = radius + border
        shade.frame = outer
        shade.shadowPath = CGPath(roundedRect: CGRect(origin: .zero, size: outer.size), cornerWidth: radius + border,
                                  cornerHeight: radius + border, transform: nil)
        face.frame = inner
        face.cornerRadius = radius
        CATransaction.commit()
    }

    override var mouseDownCanMoveWindow: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.cursorUpdate, .activeAlways, .inVisibleRect], owner: self))
    }

    override func cursorUpdate(with event: NSEvent) { NSCursor.openHand.set() }

    override func mouseDown(with event: NSEvent) {
        NSCursor.closedHand.set()
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        NSCursor.openHand.set()
        super.mouseUp(with: event)
    }

    /// 只有镜子里面接鼠标，四周阴影的地方点下去是后面的窗口。
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return bounds.insetBy(dx: MirrorPanel.margin, dy: MirrorPanel.margin).contains(local) ? self : nil
    }
}
