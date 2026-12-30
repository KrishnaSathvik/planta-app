import SwiftUI

extension Font {
    /// Headlines and names. Text sizes follow the reader's own setting.
    static func head(_ size: CGFloat, _ style: Font.TextStyle = .title) -> Font { .custom("GardenDisplay-Bold", size: size, relativeTo: style) }
    static func mid(_ size: CGFloat, _ style: Font.TextStyle = .headline) -> Font { .custom("GardenDisplay-SemiBold", size: size, relativeTo: style) }
    static func read(_ size: CGFloat = 16, _ style: Font.TextStyle = .body) -> Font { .custom("GardenText-Regular", size: size, relativeTo: style) }
    static func med(_ size: CGFloat = 16, _ style: Font.TextStyle = .body) -> Font { .custom("GardenText-Medium", size: size, relativeTo: style) }
    static func semi(_ size: CGFloat = 16, _ style: Font.TextStyle = .body) -> Font { .custom("GardenText-SemiBold", size: size, relativeTo: style) }
}

enum Brand {
    /// Read from the one place the name is set, Config/Name.xcconfig.
    static let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Garden"
}

// MARK: Buttons

struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var on
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.semi(17)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(on ? Ink.onGreen : Ink.sub)
            .frame(maxWidth: .infinity, minHeight: 28).padding(.vertical, 12).padding(.horizontal, 16)
            .background(on ? Ink.greenFill : Ink.soft, in: .rect(cornerRadius: 16, style: .continuous))
            .opacity(c.isPressed ? 0.8 : 1).contentShape(.rect)
    }
}
struct SoftButton: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.semi(17)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).foregroundStyle(Ink.main)
            .frame(maxWidth: .infinity, minHeight: 28).padding(.vertical, 12).padding(.horizontal, 16)
            .background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous))
            .opacity(c.isPressed ? 0.7 : 1).contentShape(.rect)
    }
}
struct TextButton: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.font(.semi(16)).foregroundStyle(Ink.greenText).frame(minHeight: 44).contentShape(.rect).opacity(c.isPressed ? 0.6 : 1) }
}
struct Press: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(.rect).opacity(c.isPressed ? 0.75 : 1) } }

// MARK: Pages

/// Scrolls on the phone. When a whole-page picture is taken it lays everything out at once.
struct PageScroll<Content: View>: View {
    @Environment(\.wholePage) private var whole
    @Environment(\.pageDepth) private var depth
    @ViewBuilder var content: Content
    var body: some View {
        if whole {
            content.fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { WholePage.shared.heights[depth] = $0 }
                .offset(y: -WholePage.shared.shift)
                .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        } else { ScrollView { content }.scrollDismissesKeyboard(.interactively) }
    }
}
extension EnvironmentValues {
    @Entry var wholePage = false
    @Entry var pageDepth = 0
}
@Observable final class WholePage {
    static let shared = WholePage()
    @ObservationIgnored var heights: [Int: CGFloat] = [:]
    var shift: CGFloat = 0
    @ObservationIgnored var foot: CGFloat = 0
    var height: CGFloat { heights.max { $0.key < $1.key }?.value ?? 0 }
}

/// A plain page with a title in the bar.
struct Page<Content: View, Foot: View>: View {
    let title: String
    var spacing: CGFloat = 28
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    init(_ title: String, spacing: CGFloat = 28, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) { self.title = title; self.spacing = spacing; self.content = content(); self.foot = foot() }
    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: spacing) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 32)
        }
        .background(Ink.page)
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { if Foot.self != EmptyView.self { Footer { foot } } }
    }
}
extension Page where Foot == EmptyView { init(_ title: String, spacing: CGFloat = 28, @ViewBuilder content: () -> Content) { self.init(title, spacing: spacing, content: content, foot: { EmptyView() }) } }

struct Footer<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        // Nothing to press yet means no bar at all.
        Group(subviews: content) { s in
            if !s.isEmpty {
                VStack(spacing: 10) { ForEach(s) { $0 } }
                    .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 8).frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { WholePage.shared.foot = $0 }
                    .background(Ink.page).overlay(alignment: .top) { Rectangle().fill(Ink.line).frame(height: 0.5) }
            }
        }
    }
}

/// A page that opens on a living plant: photo to the top edge, words on a clean sheet below.
struct PhotoPage<Content: View, Foot: View>: View {
    let photo: Picture
    var height: CGFloat = 340
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    init(_ photo: Picture, height: CGFloat = 340, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) { self.photo = photo; self.height = height; self.content = content(); self.foot = foot() }
    var body: some View {
        PageScroll {
            VStack(spacing: 0) {
                PhotoView(photo, showCredit: true).frame(height: height).frame(maxWidth: .infinity).clipped()
                VStack(alignment: .leading, spacing: 30) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 36)
                    .background(Ink.page, in: .rect(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous))
                    .padding(.top, -28)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Ink.page)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { if Foot.self != EmptyView.self { Footer { foot } } }
    }
}
extension PhotoPage where Foot == EmptyView { init(_ photo: Picture, height: CGFloat = 340, @ViewBuilder content: () -> Content) { self.init(photo, height: height, content: content, foot: { EmptyView() }) } }

/// A part of a page: the answer as its heading, then the thing itself.
struct Part<Content: View>: View {
    var title: String?
    var note: String?
    var to: Route?
    @ViewBuilder var content: Content
    init(_ title: String? = nil, note: String? = nil, to: Route? = nil, @ViewBuilder content: () -> Content) { self.title = title; self.note = note; self.to = to; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                if let to { NavigationLink(value: to) { head(title, arrow: true) }.buttonStyle(Press()) } else { head(title, arrow: false) }
            }
            content
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func head(_ t: String, arrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(t).font(.mid(21, .title3)).foregroundStyle(Ink.main).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                if arrow { Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.sub).accessibilityHidden(true) }
            }
            if let note { Text(note).font(.read(15, .subheadline)).foregroundStyle(Ink.sub).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
        }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

/// Big words at the top of a page.
struct Headline: View {
    let text: String
    var sub: String?
    init(_ text: String, _ sub: String? = nil) { self.text = text; self.sub = sub }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text).font(.head(29)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if let sub { Text(sub).font(.read(17)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A line that leads somewhere, with a plant's photo in front.
struct Row<Trailing: View>: View {
    var photo: Picture?
    var symbol: String?
    /// A drawing of what someone would see on the plant, for problems without a photo.
    var sign: String?
    var tint: Color = Ink.greenText
    let title: String
    var sub: String?
    var arrow = true
    @ViewBuilder var trailing: Trailing
    init(photo: Picture? = nil, symbol: String? = nil, sign: String? = nil, tint: Color = Ink.greenText, _ title: String, _ sub: String? = nil, arrow: Bool = true, @ViewBuilder trailing: () -> Trailing) { self.sign = sign; self.photo = photo; self.symbol = symbol; self.tint = tint; self.title = title; self.sub = sub; self.arrow = arrow; self.trailing = trailing() }
    var body: some View {
        HStack(spacing: 14) {
            if let photo { PhotoView(photo).frame(width: 56, height: 56).clipShape(.rect(cornerRadius: 14, style: .continuous)) }
            if let sign { SignMark(id: sign).frame(width: 32, height: 32).frame(width: 56, height: 56).background(Ink.soft, in: .rect(cornerRadius: 14, style: .continuous)) }
            if let symbol { Image(systemName: symbol).font(.system(size: 21, weight: .medium)).foregroundStyle(tint).frame(width: 56, height: 56).background(Ink.soft, in: .rect(cornerRadius: 14, style: .continuous)).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.semi(17)).foregroundStyle(Ink.main)
                if let sub { Text(sub).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
            }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            trailing
            if arrow { Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.faint).accessibilityHidden(true) }
        }.frame(minHeight: 56).contentShape(.rect)
    }
}
extension Row where Trailing == EmptyView { init(photo: Picture? = nil, symbol: String? = nil, sign: String? = nil, tint: Color = Ink.greenText, _ title: String, _ sub: String? = nil, arrow: Bool = true) { self.init(photo: photo, symbol: symbol, sign: sign, tint: tint, title, sub, arrow: arrow, trailing: { EmptyView() }) } }

/// A few words in color saying how something stands.
struct Stamp: View { let text: String; var color: Color = Ink.greenText
    init(_ text: String, _ color: Color = Ink.greenText) { self.text = text; self.color = color }
    var body: some View { Text(text).font(.semi(15, .subheadline)).foregroundStyle(color).fixedSize(horizontal: false, vertical: true) } }

struct Choice: View {
    let title: String; var sub: String?; let on: Bool; let tap: () -> Void
    init(_ title: String, _ sub: String? = nil, on: Bool, tap: @escaping () -> Void) { self.title = title; self.sub = sub; self.on = on; self.tap = tap }
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) { Text(title).font(.semi(17)).foregroundStyle(Ink.main); if let sub { Text(sub).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(on ? Ink.green : Ink.faint)
            }.padding(.horizontal, 16).padding(.vertical, 14).frame(minHeight: 60)
            .background(on ? Ink.greenSoft : Ink.soft, in: .rect(cornerRadius: 18, style: .continuous))
        }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct Pill: View { let text: String; let on: Bool; let tap: () -> Void
    var body: some View { Button(action: tap) { Text(text).font(.semi(15, .subheadline)).foregroundStyle(on ? Ink.page : Ink.main).padding(.horizontal, 15).frame(minHeight: 40).background(on ? Ink.main : Ink.soft, in: .capsule) }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : []) } }

/// Wraps onto new lines.
struct Flow: Layout {
    var gap: CGFloat = 8
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { let r = rows(p.width ?? 320, subviews); return CGSize(width: p.width ?? 320, height: r.last.map { $0.y + $0.h } ?? 0) }
    func placeSubviews(in b: CGRect, proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) { for r in rows(b.width, subviews) { var x = b.minX; for i in r.items { let s = subviews[i].sizeThatFits(.init(width: b.width, height: nil)); subviews[i].place(at: CGPoint(x: x, y: b.minY + r.y), proposal: .init(s)); x += s.width + gap } } }
    private func rows(_ w: CGFloat, _ v: Subviews) -> [(items: [Int], y: CGFloat, h: CGFloat)] {
        var out: [(items: [Int], y: CGFloat, h: CGFloat)] = [], cur: [Int] = [], x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0
        for i in v.indices { let s = v[i].sizeThatFits(.init(width: w, height: nil)); if x > 0, x + s.width > w + 0.5 { out.append((cur, y, h)); y += h + gap; cur = []; x = 0; h = 0 }; cur.append(i); x += s.width + gap; h = max(h, s.height) }
        if !cur.isEmpty { out.append((cur, y, h)) }; return out
    }
}
struct Rule: View { var body: some View { Rectangle().fill(Ink.line).frame(height: 1) } }
struct Toast: View { let text: String; var body: some View { Text(text).font(.semi(15, .subheadline)).foregroundStyle(Ink.page).padding(.horizontal, 18).padding(.vertical, 12).background(Ink.main, in: .capsule).padding(.horizontal, 24).accessibilityAddTraits(.isStaticText) } }
