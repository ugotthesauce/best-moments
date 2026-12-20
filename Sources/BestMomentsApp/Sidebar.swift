import MomentsCore
import SwiftUI

struct Sidebar: View {
    @Bindable var desk: Desk
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles").foregroundStyle(P.deep).font(.system(size: 18))
                    .frame(width: 31, height: 31).background { PearlFace(highlighted: true) }
                Text("best moments").font(.system(size: 17.5, weight: .semibold)).tracking(-0.65).lineLimit(1)
                    .minimumScaleFactor(0.85)
            }.padding(.top, 60)
            Text("one video at a time").font(.system(size: 11.5)).foregroundStyle(P.secondary).padding(.top, 14)
            Text("workspace").font(.system(size: 11, weight: .semibold)).tracking(1).foregroundStyle(P.secondary)
                .padding(.top, 36).padding(.bottom, 12)
            VStack(spacing: 6) {
                nav(
                    "your video", "film",
                    active: desk.panel == .setup && desk.video == nil || desk.panel == .picks && desk.showFull
                ) {
                    desk.fullVideo()
                }
                nav(
                    "top picks", "sparkles", active: desk.panel == .picks && !desk.showFull && !desk.savedGroup,
                    count: desk.visiblePicks?.moments.count
                ) {
                    desk.showPicks()
                }.disabled(desk.visiblePicks == nil)
                nav(
                    "saved clips", "bookmark",
                    active: desk.panel == .saved || (desk.savedGroup && desk.panel == .picks),
                    count: desk.keeps.count
                ) { desk.showSaved() }
                nav(
                    "set the vibe", "slider.horizontal.3", active: desk.panel == .setup && desk.video != nil,
                    raised: true
                ) {
                    desk.setup()
                }.padding(.top, 13)
            }.disabled(desk.busy)
            Spacer(minLength: 12)
            Button {
                desk.revealExports()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "folder")
                    Text("export folder")
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.system(size: 10))
                }
                .padding(.vertical, 10).contentShape(Rectangle())
            }.buttonStyle(Quiet(size: 12)).help("open movies / best moments in finder")
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle().fill(Color(pearl: 0x88a28c)).frame(width: 6, height: 6)
                    Text("original on mac").font(.system(size: 11.5, weight: .medium))
                }
                Text("only the clips you export get their own files.").fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)
                    .font(.system(size: 11)).foregroundStyle(P.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(11)
                .background(.white.opacity(0.48), in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(P.line, lineWidth: 0.75)).padding(.top, 7)
            Text("best moments for mac").font(.system(size: 10)).foregroundStyle(P.secondary).padding(.top, 16)
                .padding(.bottom, 19)
        }.padding(.horizontal, 17).frame(width: 184).background { GlassPanel() }
            .overlay(alignment: .trailing) { P.line.frame(width: 0.7) }
    }
    private func nav(
        _ name: String, _ icon: String, active: Bool, count: Int? = nil, raised: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon).font(.system(size: 14)).frame(width: 17).foregroundStyle(
                    raised || active ? P.accent : P.secondary)
                Text(name).font(.system(size: 13, weight: active || raised ? .semibold : .regular))
                Spacer(minLength: 3)
                if let count {
                    Text(String(count)).monospacedDigit().font(.system(size: 11)).foregroundStyle(P.secondary)
                }
            }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 40).contentShape(Rectangle())
                .background { if active || raised { PearlFace(highlighted: raised) } }
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
    }
}
