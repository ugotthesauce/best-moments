import MomentsCore
import SwiftUI
import UniformTypeIdentifiers

struct Workspace: View {
    @Bindable var desk: Desk
    var body: some View {
        ZStack {
            Backdrop()
            HStack(spacing: 14) {
                Sidebar(desk: desk)
                VStack(spacing: 0) {
                    Header(desk: desk)
                    Group {
                        if let media = desk.video {
                            CenterColumn(desk: desk, media: media)
                        } else {
                            Landing(desk: desk)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).panel()
                RightColumn(desk: desk).frame(width: 330)
            }
            .padding(14)
            if desk.dragging {
                RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(
                    P.ink.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [12, 6])
                )
                .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(8).allowsHitTesting(false)
                Text("drop one video here").font(jakarta(22, .semibold)).foregroundStyle(P.ink)
                    .padding(26).background { Frost(radius: 17, primary: true) }.allowsHitTesting(false)
            }
            if desk.loading {
                HStack(spacing: 14) {
                    ProgressView().controlSize(.small).tint(P.ink)
                    Text("opening video…")
                }
                .font(jakarta(14, .medium)).foregroundStyle(P.ink).padding(18)
                .background { Frost(radius: 15, primary: true) }
            }
        }
        .overlay(alignment: .bottom) {
            if let notice = desk.banner { NoticeView(desk: desk, notice: notice).padding(28) }
        }
        .frame(minWidth: 980, minHeight: 650)
        .foregroundStyle(P.ink).font(jakarta(13)).tint(P.ink)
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
        HStack(spacing: 9) {
            if desk.video != nil {
                Image(systemName: "film").font(.system(size: 13)).foregroundStyle(P.muted)
            }
            Text(desk.video?.name ?? "your video").font(jakarta(15, .bold)).tracking(-0.2).foregroundStyle(P.ink)
                .lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 6)
            Button {
                desk.openDialog()
            } label: {
                ActionLabel(symbol: "folder", text: "open video")
            }.buttonStyle(PearlButton(small: true)).disabled(desk.busy).keyboardShortcut("o", modifiers: .command)
        }.padding(.horizontal, 20).frame(height: 58)
    }
}
struct Landing: View {
    @Bindable var desk: Desk
    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 0) {
                Image(systemName: "square.and.arrow.up").font(.system(size: 22, weight: .light))
                    .foregroundStyle(P.ink).frame(width: 60, height: 60).background { Frost(radius: 18) }
                    .accessibilityHidden(true)
                (Text("drop a video ") + Text("here").italic())
                    .font(jakarta(42, .bold)).tracking(-1.6).foregroundStyle(P.ink)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).padding(.top, 22)
                Text("get up to four short clips. you choose what to keep.")
                    .font(jakarta(15)).foregroundStyle(P.soft).multilineTextAlignment(.center).lineSpacing(4)
                    .padding(.top, 10)
                Button {
                    desk.openDialog()
                } label: {
                    Text("choose a video")
                }.buttonStyle(PearlButton(primary: true)).padding(.top, 24)
            }
            .padding(22)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .shimmer(19)
            if let url = desk.example {
                HStack(spacing: 14) {
                    SamplePoster(url: url)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("golden hour").font(jakarta(14, .semibold)).foregroundStyle(P.ink)
                        Text("illustrated sample · 1:44").font(jakarta(12.5)).foregroundStyle(P.soft)
                    }
                    Spacer(minLength: 4)
                    Button {
                        desk.open(url)
                    } label: {
                        ActionLabel(symbol: "play.fill", text: "try sample", primary: true)
                    }.buttonStyle(PearlButton(small: true))
                }
                .padding(.horizontal, 12).padding(.vertical, 10).shimmer(13)
            }
            HStack(spacing: 6) {
                Image(systemName: "lock").font(.system(size: 11))
                Text("opening a video never starts a review.").font(jakarta(12))
                Spacer()
            }.foregroundStyle(P.muted)
        }
        .padding(.horizontal, 20).padding(.bottom, 16)
    }
    struct SamplePoster: View {
        let url: URL
        @State private var poster: NSImage?
        var body: some View {
            ZStack {
                P.frame
                if let poster { Image(nsImage: poster).resizable().scaledToFill() }
            }.frame(width: 72, height: 42).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(
                        Color.white.opacity(0.8), lineWidth: 1)
                )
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
                Image(systemName: "exclamationmark.circle")
                Text(error).fixedSize(horizontal: false, vertical: true)
            case .info(let message):
                Image(systemName: "checkmark.circle")
                Text(message)
            case .exported(let url):
                Image(systemName: "checkmark.circle.fill")
                Text("exported to movies / best moments")
                Button("show in finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                    desk.banner = nil
                }
                .buttonStyle(PearlButton(small: true))
            }
            Button {
                desk.banner = nil
            } label: {
                Image(systemName: "xmark").foregroundStyle(P.muted).frame(width: 20, height: 24)
            }
            .buttonStyle(Quiet()).accessibilityLabel("dismiss")
        }
        .font(jakarta(13.5, .medium)).foregroundStyle(P.ink)
        .padding(.horizontal, 17).padding(.vertical, 12)
        .background { Frost(radius: 15, primary: true) }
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
                    let sign = e.keyCode == 123 ? -1 : 1
                    // shift + arrow moves through the playing moment by one second; a plain arrow moves one frame.
                    if e.modifierFlags.contains(.shift) && desk.playingSelection {
                        desk.stepInMoment(Double(sign))
                    } else {
                        desk.playback.nudge(sign)
                    }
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
