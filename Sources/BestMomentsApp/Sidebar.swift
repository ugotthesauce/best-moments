import MomentsCore
import SwiftUI

struct Sidebar: View {
    @Bindable var desk: Desk
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Image(systemName: "play.rectangle").font(.system(size: 14, weight: .regular)).foregroundStyle(P.ink)
                    .frame(width: 30, height: 30).background { Frost(radius: 9) }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("best moments").font(jakarta(14.5, .bold)).tracking(-0.3).foregroundStyle(P.ink)
                        .lineLimit(1).minimumScaleFactor(0.85)
                    Text("one video at a time").font(jakarta(11.5)).foregroundStyle(P.muted).lineLimit(1)
                }
            }.padding(.horizontal, 6).padding(.bottom, 20)
            Text("workspace").font(jakarta(11, .semibold)).foregroundStyle(P.muted)
                .padding(.horizontal, 10).padding(.bottom, 6)
            VStack(spacing: 3) {
                nav(
                    "your video", "film",
                    active: desk.panel == .setup && desk.video == nil || desk.panel == .picks && desk.showFull
                ) {
                    desk.fullVideo()
                }
                nav(
                    "top moments", "sparkle", active: desk.panel == .picks && !desk.showFull && !desk.savedGroup,
                    count: desk.visiblePicks?.moments.count
                ) {
                    desk.showPicks()
                }.disabled(desk.visiblePicks == nil)
                nav(
                    "saved clips", "bookmark",
                    active: desk.panel == .saved || (desk.savedGroup && desk.panel == .picks),
                    count: desk.keeps.count
                ) { desk.showSaved() }
                nav("set the vibe", "slider.horizontal.3", active: desk.panel == .setup && desk.video != nil) {
                    desk.setup()
                }
            }.disabled(desk.busy)
            Spacer(minLength: 12)
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    desk.revealExports()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "folder").font(.system(size: 13)).foregroundStyle(P.muted)
                            .frame(width: 24, height: 24)
                        Text("export folder")
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.system(size: 11)).foregroundStyle(P.muted)
                    }
                    .padding(.horizontal, 10).frame(minHeight: 34).contentShape(Rectangle())
                }.buttonStyle(Quiet(size: 13.5)).help("open movies / best moments in finder")
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Circle().fill(P.onMac).frame(width: 7, height: 7)
                        Text("original on mac").font(jakarta(12, .semibold)).foregroundStyle(P.ink)
                    }
                    Text("only the clips you export get their own files.").font(jakarta(12)).foregroundStyle(P.body)
                        .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 10)
                    .shimmer(11)
                Text("best moments for mac").font(jakarta(11)).foregroundStyle(P.muted).padding(.horizontal, 6)
            }
        }
        // leaves room at the top for the window's close, minimize and zoom buttons.
        .padding(.top, 44).padding(.horizontal, 12).padding(.bottom, 16)
        .frame(width: 206).frame(maxHeight: .infinity, alignment: .top).panel()
    }
    private func nav(
        _ name: String, _ icon: String, active: Bool, count: Int? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 13, weight: .regular))
                    .foregroundStyle(active ? P.ink : P.muted)
                    .frame(width: 24, height: 24)
                    .background { if active { Frost(radius: 7) } }
                Text(name).font(jakarta(13.5, active ? .semibold : .medium)).foregroundStyle(active ? P.ink : P.body)
                    .lineLimit(1)
                Spacer(minLength: 3)
                if let count {
                    Text(String(count)).monospacedDigit().font(jakarta(12)).foregroundStyle(P.muted)
                }
            }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 36).contentShape(Rectangle())
                .background { if active { Shimmer(radius: 11) } }
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
    }
}
