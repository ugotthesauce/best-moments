import MomentsCore
import SwiftUI
import UniformTypeIdentifiers

struct Workspace: View {
    @Bindable var desk: Desk
    var body: some View {
        GeometryReader { box in
            ZStack {
                PearlBackground()
                HStack(spacing: 0) {
                    Sidebar(desk: desk).frame(maxHeight: .infinity)
                    VStack(spacing: 0) {
                        Header(desk: desk)
                        HStack(spacing: 0) {
                            Group {
                                if let media = desk.video {
                                    CenterColumn(desk: desk, media: media)
                                } else {
                                    Landing(desk: desk)
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(
                                LinearGradient(
                                    colors: [.white.opacity(0.65), .white.opacity(0.38), P.cream.opacity(0.25)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                            RightColumn(desk: desk)
                                .frame(width: box.size.width > 1150 ? 354 : 332)
                        }
                    }
                }
                if desk.dragging {
                    RoundedRectangle(cornerRadius: 18).strokeBorder(
                        P.honey, style: StrokeStyle(lineWidth: 3, dash: [12, 6])
                    )
                    .background(P.cream.opacity(0.74)).padding(8).allowsHitTesting(false)
                    Text("drop one video here").font(.system(size: 22, weight: .semibold))
                        .padding(26).background { PearlFace(rounded: 17) }.allowsHitTesting(false)
                }
                if desk.loading {
                    HStack(spacing: 14) {
                        ProgressView().controlSize(.small)
                        Text("opening video…")
                    }
                    .font(.system(size: 14, weight: .medium)).padding(18).background { PearlFace() }
                }
            }
            .overlay(alignment: .bottom) {
                if let notice = desk.banner { NoticeView(desk: desk, notice: notice).padding(20) }
            }
        }
        .frame(minWidth: 980, minHeight: 650)
        .foregroundStyle(P.ink).font(.system(size: 13)).tint(P.accent)
        .preferredColorScheme(.light).ignoresSafeArea()
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $desk.dragging) { files in
            guard files.count == 1, let provider = files.first else {
                desk.say(.info("drop one video at a time."))
                return false
            }
            guard !desk.busy else {
                desk.say(.info("finish or cancel the current task first."))
                return false
            }
            _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { bytes, _ in
                let file = bytes.flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
                Task { @MainActor in
                    guard !desk.busy else { return }
                    if let file, file.isFileURL {
                        desk.open(file)
                    } else {
                        desk.say(.error("drag a video from finder, or choose open video."))
                    }
                }
            }
            return true
        }
        .background { WindowSetup(desk: desk) }
    }
}
struct Header: View {
    @Bindable var desk: Desk
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "film").font(.system(size: 15)).foregroundStyle(P.accent)
            Text(desk.video?.name ?? "your video").font(.system(size: 14, weight: .semibold)).lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            Button {
                desk.openDialog()
            } label: {
                ActionLabel(symbol: "folder", text: "open video")
            }.buttonStyle(PearlButton(small: true)).disabled(desk.busy).keyboardShortcut("o", modifiers: .command)
        }.padding(.horizontal, 25).frame(height: 58)
            .background(
                LinearGradient(
                    colors: [.white.opacity(0.62), .white.opacity(0.32), .white.opacity(0.54)], startPoint: .leading,
                    endPoint: .trailing)
            )
            .overlay(alignment: .bottom) { P.line.frame(height: 0.8) }
    }
}
struct Landing: View {
    @Bindable var desk: Desk
    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.88), P.cream.opacity(0.38), .white.opacity(0.70)],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        P.honey.opacity(0.52), style: StrokeStyle(lineWidth: 1.15, lineCap: .round, dash: [5, 7]))
                VStack(spacing: 18) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().scaledToFit().frame(
                        width: 112, height: 112
                    ).accessibilityHidden(true)
                    Text("drop a video here").font(.system(size: 27, weight: .semibold)).tracking(-0.8)
                    Text("get up to four short clips.\nyou choose what to keep.")
                        .multilineTextAlignment(.center).font(.system(size: 15)).lineSpacing(4).foregroundStyle(
                            P.secondary)
                    Button {
                        desk.openDialog()
                    } label: {
                        ActionLabel(symbol: "folder", text: "choose a video", primary: true).padding(.horizontal, 8)
                    }.buttonStyle(PearlButton(primary: true)).padding(.top, 4)
                }.padding(22)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let url = desk.example {
                HStack(spacing: 12) {
                    SamplePoster(url: url)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("golden hour").font(.system(size: 14, weight: .semibold))
                        Text("illustrated sample · 1:44").font(.system(size: 11.5)).foregroundStyle(P.secondary)
                    }
                    Spacer(minLength: 4)
                    Button {
                        desk.open(url)
                    } label: {
                        ActionLabel(symbol: "play.fill", text: "try sample")
                    }.buttonStyle(PearlButton(small: true))
                }
            }
            HStack(spacing: 7) {
                Image(systemName: "lock").font(.system(size: 11))
                Text("opening a video never starts a review.").font(.system(size: 11.5))
                Spacer()
            }.foregroundStyle(P.secondary)
        }.padding(23)
    }
    struct SamplePoster: View {
        let url: URL
        @State private var poster: NSImage?
        var body: some View {
            ZStack {
                P.cream
                if let poster { Image(nsImage: poster).resizable().scaledToFill() }
            }.frame(width: 86, height: 55).clipShape(RoundedRectangle(cornerRadius: 8))
                .task(id: url) {
                    guard let media = try? await Media.inspect(url),
                        let image = try? await Media.frame(media, time: 19)
                    else { return }
                    poster = NSImage(cgImage: image, size: .zero)
                }
        }
    }
}
struct NoticeView: View {
    @Bindable var desk: Desk
    let notice: Desk.Notice
    var body: some View {
        HStack(spacing: 12) {
            switch notice {
            case .error(let error):
                Image(systemName: "exclamationmark.circle").foregroundStyle(P.accent)
                Text(error).fixedSize(horizontal: false, vertical: true)
            case .info(let message):
                Image(systemName: "checkmark.circle").foregroundStyle(P.accent)
                Text(message)
            case .exported(let url):
                Image(systemName: "checkmark.circle.fill").foregroundStyle(P.accent)
                Text("exported to movies / best moments")
                Button("show in finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                    desk.banner = nil
                }
                .buttonStyle(PearlButton(primary: true, small: true))
            }
            Button {
                desk.banner = nil
            } label: {
                Image(systemName: "xmark").frame(width: 20, height: 24)
            }
            .buttonStyle(Quiet()).accessibilityLabel("dismiss")
        }.padding(.horizontal, 17).padding(.vertical, 12)
            .background { PearlFace(rounded: 15) }.shadow(color: P.shadow.opacity(0.14), radius: 10, y: 3)
            .frame(maxWidth: 635)
    }
}

struct WindowSetup: NSViewRepresentable {
    let desk: Desk
    func makeNSView(context: Context) -> WindowAnchor { WindowAnchor(desk: desk) }
    func updateNSView(_ nsView: WindowAnchor, context: Context) {}
}
final class WindowAnchor: NSView {
    private weak var desk: Desk?
    private var keyToken: Any?
    init(desk: Desk) {
        self.desk = desk
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { nil }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let keyToken {
            NSEvent.removeMonitor(keyToken)
            self.keyToken = nil
        }
        guard let window else { return }
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(white: 1.0, alpha: 1.0)
        window.appearance = NSAppearance(named: .aqua)
        keyToken = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak window] e in
            guard let self, let window, let desk = self.desk, e.window === window, window.attachedSheet == nil,
                !(window.firstResponder is NSTextView), !desk.loading, !desk.exporting,
                e.modifierFlags.intersection([.command, .control, .option]).isEmpty
            else { return e }
            switch e.keyCode {
            case 49:
                if desk.video != nil {
                    desk.playback.toggle()
                    return nil
                }
            case 53:
                if desk.banner != nil {
                    desk.banner = nil
                    return nil
                }
                if desk.panel == .scanning {
                    desk.cancelAnalysis()
                    return nil
                }
                if desk.panel == .trim {
                    desk.cancelTrim()
                    return nil
                }
                if desk.panel == .saved {
                    desk.leaveSaved()
                    return nil
                }
            case 123, 124:
                if desk.video != nil && desk.panel != .trim {
                    desk.playback.nudge(e.keyCode == 123 ? -1 : 1)
                    return nil
                }
            default: break
            }
            if desk.panel == .picks, let label = e.charactersIgnoringModifiers, let slot = Int(label),
                (1...4).contains(slot)
            {
                desk.chooseSlot(slot - 1)
                return nil
            }
            return e
        }
    }
}
