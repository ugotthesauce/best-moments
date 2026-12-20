import MomentsCore
import SwiftUI

struct TrimView: View {
    @Bindable var desk: Desk
    var body: some View {
        if let m = desk.active, let video = desk.video {
            VStack(alignment: .leading, spacing: 19) {
                Masthead(symbol: "slider.horizontal.3", name: "adjust start & end")
                Text(m.title).font(.system(size: 20, weight: .semibold)).tracking(-0.45).lineLimit(2)
                Text("move either end, then play the selection. your original stays intact.")
                    .foregroundStyle(P.secondary).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
                let step = video.step
                trimControl(start: true, step: step)
                trimControl(start: false, step: step)
                HStack {
                    Button {
                        desk.previewTrim(play: true)
                    } label: {
                        ActionLabel(symbol: "play.fill", text: "preview trim")
                    }.buttonStyle(PearlButton())
                    Spacer()
                    Tag(text: lengthText(desk.trimEnd - desk.trimStart))
                }
                Button("reset changes") { desk.startTrim() }.buttonStyle(Quiet(color: P.accent))
                Spacer()
                Caption(
                    text: desk.isKept(m.id)
                        ? "applying updates this saved selection." : "you can still keep or export after adjusting.")
                HStack {
                    Button("cancel") { desk.cancelTrim() }.buttonStyle(PearlButton(fill: true))
                    Button("apply") { desk.applyTrim() }.buttonStyle(PearlButton(primary: true, fill: true))
                }
            }
        }
    }
    @ViewBuilder private func trimControl(start: Bool, step: Double) -> some View {
        let bounds = desk.bounds
        let lower = start ? bounds.lowerBound : min(bounds.upperBound, desk.trimStart + 0.25)
        let upper = start ? max(bounds.lowerBound, desk.trimEnd - 0.25) : bounds.upperBound
        let binding = Binding<Double>(
            get: { start ? desk.trimStart : desk.trimEnd },
            set: { new in
                let clipped = min(upper, max(lower, new))
                if start { desk.trimStart = clipped } else { desk.trimEnd = clipped }
                desk.previewTrim(atEnd: !start)
            })
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                FieldLabel(text: start ? "start" : "end")
                Spacer()
                Text(stamp(binding.wrappedValue, precise: true)).font(.system(size: 14, weight: .medium))
                    .monospacedDigit()
            }
            if upper > lower {
                Slider(value: binding, in: lower...upper).tint(P.accent).accessibilityLabel(
                    start ? "start time" : "end time")
            }
            HStack {
                ForEach([-1, 1], id: \.self) { sign in
                    Button {
                        binding.wrappedValue += Double(sign) * step
                    } label: {
                        ActionLabel(
                            symbol: sign < 0 ? "backward.frame" : "forward.frame",
                            text: sign < 0 ? "earlier" : "later")
                    }.buttonStyle(PearlButton(small: true, fill: true)).help("adjust by one frame")
                }
            }
        }
    }
}

struct SavedView: View {
    @Bindable var desk: Desk
    @State private var removing: SavedClip?
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Masthead(symbol: "bookmark", name: "saved clips", detail: String(desk.keeps.count))
            Text("bookmarks point to your original videos. export a clip to keep a separate file.")
                .font(.system(size: 12)).lineSpacing(3).foregroundStyle(P.secondary).fixedSize(
                    horizontal: false, vertical: true)
            Button {
                desk.leaveSaved()
            } label: {
                ActionLabel(symbol: "arrow.left", text: "back")
            }.buttonStyle(PearlButton(small: true))
            if desk.keeps.isEmpty {
                Spacer()
                VStack(spacing: 14) {
                    Image(systemName: "bookmark").font(.system(size: 26)).foregroundStyle(P.honey)
                    Text("nothing saved yet").font(.system(size: 16, weight: .semibold))
                    Caption(text: "choose keep clip on any pick.").multilineTextAlignment(.center)
                }.frame(maxWidth: .infinity)
                Spacer()
            } else {
                LazyVStack(spacing: 11) {
                    ForEach(desk.keeps) { saved in
                        HStack(spacing: 9) {
                            Button {
                                if desk.review?.moment(saved.id) != nil {
                                    desk.choose(saved.id, play: false)
                                } else {
                                    desk.open(saved.video.url, saved: saved)
                                }
                            } label: {
                                HStack(spacing: 9) {
                                    Thumb(saved: saved)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(saved.pick.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                        Caption(text: saved.video.name).lineLimit(1).truncationMode(.middle)
                                        Caption(
                                            text:
                                                "\(stamp(saved.pick.start,precise:true)) – \(stamp(saved.pick.end,precise:true))"
                                        )
                                    }
                                    Spacer(minLength: 1)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                            Button {
                                removing = saved
                            } label: {
                                Image(systemName: "bookmark.slash").frame(width: 26, height: 31)
                            }.buttonStyle(Quiet()).help("remove bookmark").accessibilityLabel("remove saved clip")
                        }.padding(11).background { PearlFace() }
                    }
                }
                Spacer()
            }
        }.confirmationDialog(
            "remove this bookmark?",
            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            titleVisibility: .visible, presenting: removing
        ) { clip in
            Button("remove bookmark", role: .destructive) { desk.unkeep(clip.id) }
            Button("cancel", role: .cancel) {}
        } message: { _ in
            Text("your original video and exported files will stay where they are.")
        }
    }
    struct Thumb: View {
        let saved: SavedClip
        @State private var image: NSImage?
        var body: some View {
            ZStack {
                P.cream
                if let image {
                    Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "film").foregroundStyle(P.secondary)
                }
            }.frame(width: 55, height: 52).clipShape(RoundedRectangle(cornerRadius: 6))
                .task(id: saved.id) {
                    if let cg = try? await Media.frame(saved.video, time: saved.pick.imageTime, pixels: 180),
                        !Task.isCancelled
                    {
                        image = NSImage(cgImage: cg, size: .zero)
                    }
                }
        }
    }
}
