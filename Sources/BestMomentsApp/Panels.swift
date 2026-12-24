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
                    case .picks: MomentsView(desk: desk, compact: box.size.height < 655)
                    case .trim: TrimView(desk: desk)
                    case .saved: SavedView(desk: desk)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: max(0, box.size.height - 16), alignment: .topLeading)
                .padding(.horizontal, 16).padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.never)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .panel()
    }
}
struct RequestView: View {
    @Bindable var desk: Desk
    @FocusState private var editing: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Masthead(Text("find best moments"))
            HStack(spacing: 12) {
                Image(systemName: "film").font(.system(size: 14)).foregroundStyle(P.ink)
                    .frame(width: 34, height: 34).background { Frost(radius: 10) }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(desk.video?.name ?? "choose one video").font(jakarta(13.5, .semibold)).foregroundStyle(P.ink)
                        .lineLimit(1).truncationMode(.middle)
                    Text(
                        desk.video.map { "\(stamp($0.duration)) · this video only" } ?? "drop it here or open a file"
                    )
                    .font(jakarta(12)).foregroundStyle(P.soft)
                }
                Spacer(minLength: 0)
            }.padding(.horizontal, 12).padding(.vertical, 10).shimmer(13)
            group(desk.mode == .chat ? "what should i look for? (optional)" : "what should i look for?") {
                if desk.mode == .chat {
                    ZStack(alignment: .topLeading) {
                        Frost(radius: 11)
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(P.ink.opacity(editing ? 0.3 : 0), lineWidth: 1).allowsHitTesting(false)
                        if desk.brief.isEmpty {
                            Text(
                                desk.vibe == .best
                                    ? "leave this blank for the strongest visual moments."
                                    : (desk.vibe == .cute
                                        ? "look for playful smiles and natural eye contact."
                                        : "look for relaxed, candid moments.")
                            )
                            .font(jakarta(13.5)).foregroundStyle(P.muted).lineSpacing(3)
                            .padding(.horizontal, 11).padding(.vertical, 9).allowsHitTesting(false)
                        }
                        TextEditor(text: $desk.brief).font(jakarta(13.5)).foregroundStyle(P.ink)
                            .scrollContentBackground(.hidden)
                            .padding(.vertical, 8).padding(.horizontal, 6)
                            .focused($editing).accessibilityLabel("optional request").accessibilityIdentifier(
                                "optional-request"
                            )
                            .onChange(of: desk.brief) { _, text in
                                if text.count > 600 { desk.brief = String(text.prefix(600)) }
                            }
                    }.frame(height: 60)
                }
                HStack(spacing: 6) {
                    ForEach([Vibe.cute, .natural, .best], id: \.self) { vibe in
                        let selected = desk.vibe == vibe && (desk.brief.isEmpty || desk.mode == .local)
                        Button {
                            desk.preset(vibe)
                            editing = false
                        } label: {
                            Text(vibe.rawValue).font(jakarta(13, selected ? .semibold : .medium))
                                .lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(selected ? P.ink : P.muted)
                                .padding(.horizontal, 12).frame(height: 32).contentShape(Capsule())
                                .background { Frost(radius: 16, primary: selected, fill: selected ? nil : 0.55) }
                        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            group("how many?") {
                GlassSegments(options: [(1, "best one"), (3, "up to 3"), (4, "up to 4")], selection: $desk.count)
            }
            group("clip length") {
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
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: desk.mode == .chat ? "info.circle" : "lock").padding(.top, 1)
                    Text(
                        desk.mode == .chat
                            ? "sends preview images and your request to openai. no audio or full file. uses your chatgpt plan."
                            : "apple vision scores the framing, light and facial clarity here. no upload. custom requests use chatgpt."
                    )
                    .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }.font(jakarta(12)).foregroundStyle(P.muted)
                if let failure = desk.failure {
                    Text(failure).foregroundStyle(P.ink).font(jakarta(12.5, .semibold)).fixedSize(
                        horizontal: false, vertical: true)
                    if desk.mode == .chat && desk.video != nil {
                        Button("find moments on this mac instead") { desk.useLocal() }
                            .buttonStyle(PearlButton(small: true, fill: true))
                    }
                }
                Button {
                    editing = false
                    if desk.video == nil { desk.openDialog() } else { desk.find() }
                } label: {
                    Text(desk.video == nil ? "open video" : "find my moments")
                }.buttonStyle(PearlButton(primary: true, fill: true)).disabled(desk.busy)
                    .accessibilityIdentifier("find-my-moments")
            }
        }.animation(.easeInOut(duration: 0.16), value: desk.mode)
    }
    /// a shimmer option group with its small label.
    private func group<Content: View>(_ label: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            FieldLabel(text: label)
            content()
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading).shimmer(13)
    }
}

struct FieldLabel: View {
    let text: String
    var body: some View {
        Text(text).font(jakarta(12, .semibold)).tracking(0.1).foregroundStyle(P.label)
    }
}
struct ProgressViewPanel: View {
    @Bindable var desk: Desk
    var body: some View {
        VStack(spacing: 18) {
            Masthead(Text("find best moments"))
            Spacer()
            Image(systemName: "sparkle").font(.system(size: 28, weight: .light)).foregroundStyle(P.ink)
                .frame(width: 74, height: 74).background { Frost(radius: 22, primary: true) }
                .symbolEffect(.pulse).accessibilityHidden(true)
            Text("finding your moments").font(jakarta(21, .bold)).tracking(-0.55).foregroundStyle(P.ink)
            Text(desk.progress.text).monospacedDigit().font(jakarta(13)).foregroundStyle(P.soft)
                .lineSpacing(4).multilineTextAlignment(.center).frame(minHeight: 38)
            ProgressView(value: desk.progress.value).tint(P.ink).animation(
                .easeInOut(duration: 0.15), value: desk.progress.value)
            HStack {
                Text("review").foregroundStyle(P.ink)
                Spacer()
                Text("compare").foregroundStyle(desk.progress.value > 0.5 ? P.ink : P.muted)
                Spacer()
                Text("preview").foregroundStyle(P.muted)
            }.font(jakarta(11.5, .medium))
            Spacer()
            Button("cancel") { desk.cancelAnalysis() }.buttonStyle(PearlButton(fill: true))
            Caption(text: "you can keep watching while i look.").multilineTextAlignment(.center)
        }
    }
}
struct MomentsView: View {
    @Bindable var desk: Desk
    let compact: Bool
    var body: some View {
        if let review = desk.review, let active = desk.active {
            let n = review.moments.count
            VStack(alignment: .leading, spacing: compact ? 7 : 9) {
                Masthead(title(count: n), size: 17, detail: desk.savedGroup ? nil : (n == 1 ? "1 moment" : "\(n) moments"))
                ForEach(review.moments) { m in
                    let number = review.slot(m.id) ?? 0
                    let selected = m.id == desk.selection && !desk.showFull
                    Button {
                        desk.choose(m.id)
                    } label: {
                        MomentCard(
                            moment: m, number: number, active: selected, image: desk.thumbnails[m.id],
                            compact: compact, saved: desk.isKept(m.id), standalone: desk.savedGroup)
                    }.buttonStyle(.plain).disabled(desk.exporting)
                        .accessibilityLabel(
                            desk.savedGroup
                                ? "saved clip · \(m.title)"
                                : "moment \(number) · \(m.title)\(m.favorite ? " · top choice" : "")"
                        )
                        .accessibilityIdentifier("moment-\(number)").accessibilityAddTraits(
                            selected ? .isSelected : [])
                }
                if desk.savedGroup {
                    Caption(text: review.video.name).lineLimit(1).truncationMode(.middle).padding(.horizontal, 4)
                } else {
                    Text(
                        review.mode == .chat
                            ? "chatgpt · visual choices only · audio wasn’t reviewed"
                            : "apple vision · visual choices on this mac"
                    )
                    .font(jakarta(11.5)).foregroundStyle(P.muted).padding(.horizontal, 4).padding(.vertical, 2)
                    .help("\(review.analyzed) frames sampled locally")
                }
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(
                            desk.savedGroup
                                ? "saved clip" : (desk.showFull ? "full video" : "moment \(desk.number) of \(n)")
                        )
                        .font(jakarta(12.5, .semibold)).foregroundStyle(P.ink)
                        Spacer()
                        Text(lengthText(desk.showFull ? review.video.duration : active.duration))
                            .font(jakarta(12.5, .medium)).foregroundStyle(P.muted)
                    }
                    if desk.showFull {
                        Button(desk.savedGroup ? "back to saved clip" : "back to moment \(desk.number)") {
                            desk.toggleFull()
                        }.buttonStyle(PearlButton(primary: true, fill: true, height: 42))
                    } else if desk.exporting {
                        HStack {
                            ProgressView().controlSize(.small).tint(P.ink)
                            Text("exporting clip…").font(jakarta(13, .medium))
                            Spacer()
                            Button("cancel") { desk.cancelExport() }.buttonStyle(Quiet())
                        }.frame(minHeight: 42)
                    } else {
                        HStack(spacing: 8) {
                            let saved = desk.isKept(active.id)
                            Button {
                                desk.keep()
                            } label: {
                                ActionLabel(symbol: saved ? "checkmark" : "bookmark", text: saved ? "kept" : "keep clip")
                            }.buttonStyle(PearlButton(fill: true, height: 42)).disabled(saved).help(
                                "save this range in saved clips")
                            Button {
                                desk.export()
                            } label: {
                                ActionLabel(symbol: "square.and.arrow.up", text: "export clip", primary: true)
                            }.buttonStyle(PearlButton(primary: true, fill: true, height: 42)).help(
                                "save a new mp4 in movies / best moments with the original audio, even when muted")
                        }
                    }
                }.padding(12).shimmer(14)
                HStack(spacing: 18) {
                    if !desk.showFull && !desk.exporting {
                        Button {
                            desk.startTrim()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "slider.horizontal.3").foregroundStyle(P.muted)
                                Text("adjust start & end")
                            }.frame(minHeight: 17)
                        }.buttonStyle(Quiet())
                    }
                    Button {
                        if desk.savedGroup { desk.showSaved() } else { desk.setup() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.left").foregroundStyle(P.muted)
                            Text(desk.savedGroup ? "saved clips" : "change the vibe")
                        }.frame(minHeight: 17)
                    }.buttonStyle(Quiet()).disabled(desk.busy)
                }.frame(maxWidth: .infinity)
                if desk.hasPrevious && desk.savedGroup {
                    Button("return to previous moments") { desk.restorePrevious() }.buttonStyle(
                        PearlButton(small: true, fill: true))
                }
            }
        }
    }
}
extension MomentsView {
    /// "your best moments", with "best" as the one italic accent word.
    func title(count: Int) -> Text {
        if desk.savedGroup { return Text("saved clip") }
        let rest: String = count == 1 ? " moment" : " moments"
        return Text("your ") + Text("best").italic() + Text(rest)
    }
}
struct MomentCard: View {
    let moment: Moment
    let number: Int
    let active: Bool
    let image: NSImage?
    let compact: Bool
    let saved: Bool
    let standalone: Bool
    @State private var hovered = false
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 11) {
                ZStack {
                    P.frame
                    if let image {
                        Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "film").foregroundStyle(P.muted)
                    }
                }.frame(width: 76, height: compact ? 42 : 48)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(
                            Color.white.opacity(0.85), lineWidth: 1))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        if moment.favorite && !standalone { Image(systemName: "sparkle").font(.system(size: 10)) }
                        Text(
                            standalone
                                ? "saved" : (moment.favorite ? "moment \(number) · top choice" : "moment \(number)")
                        )
                        .font(jakarta(11.5, .semibold)).lineLimit(1)
                        Spacer(minLength: 3)
                        if saved { Image(systemName: "bookmark.fill").font(.system(size: 10)) }
                    }.foregroundStyle(P.muted)
                    Text(moment.title).font(jakarta(14, .bold)).tracking(-0.2).foregroundStyle(P.ink).lineLimit(1)
                        .truncationMode(.tail)
                    Text(
                        "\(stamp(moment.start, precise: true)) – \(stamp(moment.end, precise: true)) · \(lengthText(moment.duration))"
                    )
                    .monospacedDigit().font(jakarta(11.5)).foregroundStyle(P.soft).lineLimit(1)
                    .minimumScaleFactor(0.83)
                }
            }
            if active {
                Text(moment.reason).font(jakarta(12)).lineSpacing(2).foregroundStyle(P.body)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background { Frost(radius: 9) }.help(moment.reason)
            }
        }.padding(9)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            .background {
                let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
                Shimmer(radius: 14)
                    .overlay(
                        shape.strokeBorder(
                            Color.white.opacity(active ? 0.95 : (hovered ? 0.85 : 0)), lineWidth: active ? 2 : 1)
                    )
                    .shadow(color: P.cardShadow.opacity(active ? 0.16 : 0), radius: 9, y: 6)
            }.onHover { hovered = $0 }
    }
}
