import MomentsCore
import SwiftUI

struct RightColumn: View {
    @Bindable var desk: Desk
    var body: some View {
        GeometryReader { box in
            ScrollView {
                Group {
                    switch desk.panel {
                    case .setup: RequestView(desk: desk)
                    case .scanning: ProgressViewPanel(desk: desk)
                    case .picks: PicksView(desk: desk, compact: box.size.height < 655)
                    case .trim: TrimView(desk: desk)
                    case .saved: SavedView(desk: desk)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: max(0, box.size.height - 38), alignment: .topLeading)
                .padding(.horizontal, 21).padding(.vertical, 19)
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.never)
        }
        .background { GlassPanel(right: true) }
        .overlay(alignment: .leading) { P.line.frame(width: 0.7) }
    }
}
struct RequestView: View {
    @Bindable var desk: Desk
    @FocusState private var editing: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Masthead(symbol: "sparkles", name: "find best moments")
            Text("find the good parts of **this video.**")
                .font(.system(size: 13)).foregroundStyle(P.secondary)
            HStack(spacing: 11) {
                Image(systemName: "film").font(.system(size: 18)).foregroundStyle(P.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text(desk.video?.name ?? "choose one video").font(.system(size: 13, weight: .semibold))
                        .lineLimit(1).truncationMode(.middle)
                    Text(
                        desk.video.map { "\(stamp($0.duration)) · this video only" } ?? "drop it here or open a file"
                    )
                    .font(.system(size: 11)).foregroundStyle(P.secondary)
                }
                Spacer(minLength: 0)
            }.padding(12).background(.white.opacity(0.65), in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(P.line, lineWidth: 0.75))
            VStack(alignment: .leading, spacing: 8) {
                FieldLabel(
                    text: desk.mode == .chat ? "what should i look for? (optional)" : "what should i look for?")
                if desk.mode == .chat {
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 11).fill(Color.white.opacity(0.90))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11).stroke(editing ? P.honey : P.line, lineWidth: 1))
                        if desk.brief.isEmpty {
                            Text(
                                desk.vibe == .best
                                    ? "leave this blank for the strongest visual moments."
                                    : (desk.vibe == .cute
                                        ? "look for playful smiles and natural eye contact."
                                        : "look for relaxed, candid moments.")
                            )
                            .font(.system(size: 13)).foregroundStyle(P.secondary.opacity(0.85)).lineSpacing(3)
                            .padding(12).allowsHitTesting(false)
                        }
                        TextEditor(text: $desk.brief).font(.system(size: 13)).scrollContentBackground(.hidden)
                            .padding(.vertical, 10).padding(.horizontal, 7)
                            .focused($editing).accessibilityLabel("optional request").accessibilityIdentifier(
                                "optional-request"
                            )
                            .onChange(of: desk.brief) { _, text in
                                if text.count > 600 { desk.brief = String(text.prefix(600)) }
                            }
                    }.frame(height: 80)
                }
                HStack(spacing: 6) {
                    ForEach([Vibe.cute, .natural, .best], id: \.self) { vibe in
                        let selected = desk.vibe == vibe && (desk.brief.isEmpty || desk.mode == .local)
                        Button {
                            desk.preset(vibe)
                            editing = false
                        } label: {
                            Text(vibe.rawValue).font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                .lineLimit(1).minimumScaleFactor(0.86).foregroundStyle(
                                    selected ? P.deep : P.secondary
                                )
                                .padding(.horizontal, 9).frame(height: 29).contentShape(Capsule())
                                .background { PearlFace(rounded: 22, highlighted: selected) }
                                .overlay(Capsule().stroke(selected ? P.honey : Color.clear, lineWidth: 1))
                        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 7) {
                FieldLabel(text: "how many?")
                GlassSegments(options: [(1, "best one"), (3, "up to 3"), (4, "up to 4")], selection: $desk.count)
            }
            VStack(alignment: .leading, spacing: 7) {
                FieldLabel(text: "clip length")
                GlassSegments(options: ClipSize.allCases.map { ($0, $0.rawValue) }, selection: $desk.size)
            }
            if let info = desk.video, info.duration < Double(desk.count) * desk.size.minimum, desk.count > 1 {
                Caption(
                    text: "this video fits up to \(max(1, Int(info.duration / desk.size.minimum))) at this length."
                )
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 10) {
                GlassSegments(options: ReviewMode.allCases.map { ($0, $0.rawValue) }, selection: $desk.mode)
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: desk.mode == .chat ? "info.circle" : "lock").padding(.top, 1)
                    Text(
                        desk.mode == .chat
                            ? "sends preview images and your request to openai. no audio or full file. uses your chatgpt plan."
                            : "apple vision scores the framing, light and facial clarity here. no upload. custom requests use chatgpt."
                    )
                    .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }.font(.system(size: 11.5)).foregroundStyle(P.secondary)
                if let failure = desk.failure {
                    Text(failure).foregroundStyle(P.accent).font(.system(size: 12, weight: .medium)).fixedSize(
                        horizontal: false, vertical: true)
                    if desk.mode == .chat && desk.video != nil {
                        Button("find picks on this mac instead") { desk.useLocal() }
                            .buttonStyle(PearlButton(small: true, fill: true))
                    }
                }
                Button {
                    editing = false
                    if desk.video == nil { desk.openDialog() } else { desk.find() }
                } label: {
                    ActionLabel(
                        symbol: desk.video == nil ? "folder" : "sparkles",
                        text: desk.video == nil ? "open video" : "find my moments", primary: true)
                }.buttonStyle(PearlButton(primary: true, fill: true)).disabled(desk.busy)
                    .accessibilityIdentifier("find-my-moments")
            }
        }.animation(.easeInOut(duration: 0.16), value: desk.mode)
    }
}

struct FieldLabel: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 12.5, weight: .semibold))
    }
}
struct ProgressViewPanel: View {
    @Bindable var desk: Desk
    var body: some View {
        VStack(spacing: 18) {
            Masthead(symbol: "sparkles", name: "find best moments")
            Spacer()
            Image(systemName: "sparkles").font(.system(size: 32, weight: .regular)).foregroundStyle(P.accent)
                .frame(width: 74, height: 74).background { PearlFace(rounded: 34, highlighted: true) }
                .symbolEffect(.pulse)
            Text("finding your moments").font(.system(size: 21, weight: .semibold)).tracking(-0.55)
            Text(desk.progress.text).monospacedDigit().font(.system(size: 13)).foregroundStyle(P.secondary)
                .lineSpacing(4).multilineTextAlignment(.center).frame(minHeight: 38)
            ProgressView(value: desk.progress.value).tint(P.accent).animation(
                .easeInOut(duration: 0.15), value: desk.progress.value)
            HStack {
                Text("review").foregroundStyle(P.deep)
                Spacer()
                Text("compare").foregroundStyle(desk.progress.value > 0.5 ? P.deep : P.secondary)
                Spacer()
                Text("preview").foregroundStyle(P.secondary)
            }.font(.system(size: 11))
            Spacer()
            Button("cancel") { desk.cancelAnalysis() }.buttonStyle(PearlButton(fill: true))
            Caption(text: "you can keep watching while i look.").multilineTextAlignment(.center)
        }
    }
}
struct PicksView: View {
    @Bindable var desk: Desk
    let compact: Bool
    var body: some View {
        if let review = desk.review, let active = desk.active {
            let n = review.moments.count
            VStack(alignment: .leading, spacing: compact ? 9 : 13) {
                Masthead(
                    symbol: desk.savedGroup ? "bookmark" : "sparkles",
                    name: desk.savedGroup ? "saved clip" : (n == 1 ? "your best moment" : "your best moments"),
                    detail: desk.savedGroup ? nil : (n == 1 ? "1 pick" : "\(n) picks"))
                VStack(spacing: compact ? 8 : 10) {
                    ForEach(review.moments) { m in
                        let number = review.slot(m.id) ?? 0
                        let selected = m.id == desk.selection && !desk.showFull
                        Button {
                            desk.choose(m.id)
                        } label: {
                            PickCard(
                                pick: m, number: number, active: selected, image: desk.thumbnails[m.id],
                                compact: compact, saved: desk.isKept(m.id), standalone: desk.savedGroup)
                        }.buttonStyle(.plain).disabled(desk.exporting)
                            .accessibilityLabel(
                                desk.savedGroup
                                    ? "saved clip · \(m.title)"
                                    : "pick \(number) · \(m.title)\(m.favorite ? " · top pick" : "")"
                            )
                            .accessibilityIdentifier("pick-\(number)").accessibilityAddTraits(
                                selected ? .isSelected : [])
                    }
                }
                if desk.savedGroup {
                    Caption(text: review.video.name).lineLimit(1).truncationMode(.middle)
                } else {
                    Text(
                        review.mode == .chat
                            ? "chatgpt · visual picks only · audio wasn’t reviewed"
                            : "apple vision · visual picks on this mac"
                    )
                    .font(.system(size: 11)).foregroundStyle(P.secondary)
                    .help("\(review.analyzed) frames sampled locally")
                }
                Spacer(minLength: 0)
                P.line.frame(height: 0.75)
                HStack {
                    Text(
                        desk.savedGroup
                            ? "saved clip" : (desk.showFull ? "full video" : "pick \(desk.number) of \(n)")
                    )
                    .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Caption(text: lengthText(desk.showFull ? review.video.duration : active.duration))
                }
                if desk.showFull {
                    Button(desk.savedGroup ? "back to saved clip" : "back to pick \(desk.number)") {
                        desk.toggleFull()
                    }.buttonStyle(PearlButton(primary: true, fill: true))
                } else if desk.exporting {
                    HStack {
                        ProgressView().controlSize(.small)
                        Text("exporting clip…")
                        Spacer()
                        Button("cancel") { desk.cancelExport() }.buttonStyle(Quiet())
                    }
                } else {
                    HStack(spacing: 9) {
                        let saved = desk.isKept(active.id)
                        Button {
                            desk.keep()
                        } label: {
                            ActionLabel(symbol: saved ? "checkmark" : "bookmark", text: saved ? "kept" : "keep clip")
                        }.buttonStyle(PearlButton(fill: true)).disabled(saved).help("save this range in saved clips")
                        Button {
                            desk.export()
                        } label: {
                            ActionLabel(symbol: "square.and.arrow.up", text: "export clip", primary: true)
                        }.buttonStyle(PearlButton(primary: true, fill: true)).help(
                            "save a new mp4 in movies / best moments with the original audio, even when muted")
                    }
                    Button {
                        desk.startTrim()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "slider.horizontal.3")
                            Text("adjust start & end")
                        }.frame(maxWidth: .infinity, minHeight: 17)
                    }.buttonStyle(Quiet(color: P.accent, size: 12))
                }
                Button {
                    if desk.savedGroup { desk.showSaved() } else { desk.setup() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.left")
                        Text(desk.savedGroup ? "saved clips" : "change the vibe")
                    }.frame(maxWidth: .infinity, minHeight: 17)
                }.buttonStyle(Quiet()).disabled(desk.busy)
                if desk.hasPrevious && desk.savedGroup {
                    Button("return to previous picks") { desk.restorePrevious() }.buttonStyle(
                        PearlButton(small: true, fill: true))
                }
            }
        }
    }
}
struct PickCard: View {
    let pick: Moment
    let number: Int
    let active: Bool
    let image: NSImage?
    let compact: Bool
    let saved: Bool
    let standalone: Bool
    @State private var hovered = false
    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 9) {
            HStack(spacing: 12) {
                ZStack {
                    P.cream
                    if let image {
                        Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "film").foregroundStyle(P.accent)
                    }
                }.frame(width: compact ? 68 : 75, height: compact ? 48 : 61)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        if pick.favorite && !standalone { Image(systemName: "sparkles").font(.system(size: 10)) }
                        Text(standalone ? "saved" : (pick.favorite ? "pick \(number) · top pick" : "pick \(number)"))
                            .tracking(0.7).font(.system(size: 10, weight: .semibold))
                        Spacer(minLength: 3)
                        if saved { Image(systemName: "bookmark.fill").font(.system(size: 10)) }
                        if active { Circle().fill(P.honey).frame(width: 6, height: 6) }
                    }.foregroundStyle(pick.favorite || active ? P.accent : P.secondary)
                    Text(pick.title).font(.system(size: 14, weight: .semibold)).tracking(-0.27).lineLimit(1)
                        .truncationMode(.tail)
                    Text(
                        "\(stamp(pick.start,precise:true)) – \(stamp(pick.end,precise:true))  ·  \(lengthText(pick.duration))"
                    )
                    .monospacedDigit().font(.system(size: 11.5)).foregroundStyle(P.secondary).lineLimit(1)
                    .minimumScaleFactor(0.83)
                }
            }
            if active {
                Text(pick.reason).lineSpacing(2).font(.system(size: 12)).foregroundStyle(P.secondary)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true).help(pick.reason)
            }
        }.padding(compact ? 9 : 11)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            .background {
                let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
                shape.fill(
                    LinearGradient(
                        colors: [.white.opacity(active ? 1 : 0.96), active ? P.vanilla : .white.opacity(0.78)],
                        startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .overlay(shape.strokeBorder(.white, lineWidth: 1.5))
                .overlay(shape.stroke(active || hovered ? P.honey : P.line, lineWidth: active ? 1.35 : 0.85))
                .shadow(color: P.shadow.opacity(active ? 0.13 : 0.065), radius: active ? 5 : 3, y: 2)
            }.onHover { hovered = $0 }
    }
}
