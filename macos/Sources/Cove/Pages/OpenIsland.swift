// SPDX-License-Identifier: GPL-3.0-or-later
// The open island: a row of pages at the top, the page below. Quiet chrome; the colour lives in the cover art,
// the tide lines and Pip.

import SwiftUI

struct OpenIsland: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var geometry: IslandGeometry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            topLine
            PageScroll(on: [.home, .today, .weather, .timer, .system, .usage, .devices, .calendar].contains(model.page)) {
                pageBody.id(model.page).transition(pageTransition)
            }
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: model.page)
            .mask(Rectangle().padding(-8))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            bar
        }
        .padding(.top, geometry.notch.hardware ? geometry.notch.height + 4 : 12)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .overlay(alignment: .topTrailing) {
            if model.mirror {
                MirrorBubble()
                    .padding(.top, (geometry.notch.hardware ? geometry.notch.height + 4 : 12) + 28)
                    .padding(.trailing, 16)
            }
        }
    }

    private var pageTransition: AnyTransition {
        switch model.settings.pageAnim {
        case "fade": return .opacity
        case "slide": return .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity)
        case "zoom": return .scale(scale: 0.94).combined(with: .opacity)
        case "rise": return .offset(y: 14).combined(with: .opacity)
        case "blur": return .opacity.combined(with: .scale(scale: 1.02))
        default: return .scale(scale: 0.97, anchor: .top).combined(with: .opacity).combined(with: .offset(y: 6))
        }
    }

    @ViewBuilder private var pageBody: some View {
        Group {
                switch model.page {
                case .home: HomePage()
                case .today: TodayPage()
                case .weather: WeatherPage()
                case .notes: NotesPage()
                case .prompter: PrompterPage()
                case .music: MusicPage()
                case .timer: FocusPage()
                case .tasks: TasksPage()
                case .calendar: CalendarPage()
                case .clipboard: ClipboardPage()
                case .files: FilesPage()
                case .devices: DevicesPage()
                case .apps: AppsPage()
                case .system: SystemPage()
                case .usage: UsagePage()
                case .agents: AgentsPage()
                case .harbor: HarborPage()
                case .glim: GlimStudio()
                case .eyes: EyeStudio()
                case .pill: PillStudio()
                case .inbox: InboxPage()
                }
        }
    }

    /// The groups that have a page turned on, in order.
    private var groups: [PageGroup] {
        PageGroup.allCases.filter { g in g != .glim && g.pages.contains { model.settings.pages.contains($0) } }
    }

    private var group: PageGroup { PageGroup.of(model.page) }

    /// The day and the time on the top line, as Lumi's, with the mirror beside them.
    private var topLine: some View {
        HStack(spacing: 8) {
            Text(Date.now, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                .font(CoveType.ui(Tokens.Size.sm, .medium)).foregroundStyle(Tokens.textMuted)
            Spacer(minLength: 8)
            if !model.agents.asking.isEmpty { Circle().fill(Tokens.warn).frame(width: 6, height: 6) }
            if model.settings.mirrorButton {
                Button {
                    Sounds.play(model.mirror ? .close : .open)
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { model.mirror.toggle() }
                } label: {
                    Image(systemName: model.mirror ? "person.crop.circle.fill" : "person.crop.circle")
                        .font(.system(size: 13)).foregroundStyle(model.mirror ? Accent.now : Tokens.textMuted)
                        .frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help("Mirror").accessibilityLabel("Mirror")
            }
            TimelineView(.everyMinute) { ctx in
                Text(ctx.date, format: .dateTime.hour().minute())
                    .font(CoveType.ui(Tokens.Size.sm, .medium)).monospacedDigit().foregroundStyle(Tokens.textMuted)
            }
        }
        .frame(height: 24)
    }

    /// Lumi's bottom bar: a round icon for each group, the open group spelled out as its pages, and the pin.
    private var bar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(groups) { g in
                    if g == group {
                        let pages = g.pages.filter { model.settings.pages.contains($0) }
                        HStack(spacing: 0) {
                            Image(systemName: g.symbol).font(.system(size: 13)).foregroundStyle(Accent.now)
                                .frame(width: 28, height: 28)
                            ForEach(pages) { page in
                                Button { model.go(to: page) } label: {
                                    Text(page.title).font(CoveType.ui(Tokens.Size.sm, .medium)).lineLimit(1).fixedSize()
                                        .foregroundStyle(model.page == page ? Tokens.textPrimary : Tokens.textMuted)
                                        .padding(.horizontal, 10).frame(height: 28)
                                        .background(Capsule().fill(model.page == page ? Tokens.ink4 : .clear))
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        Button { model.go(to: g) } label: {
                            Image(systemName: g.symbol).font(.system(size: 13)).foregroundStyle(Tokens.textMuted)
                                .frame(width: 28, height: 28).contentShape(Circle())
                        }
                        .buttonStyle(.plain).help(g.title).accessibilityLabel(g.title)
                    }
                }
                let customizing = PageGroup.glim.pages.contains(model.page)
                Button { model.go(to: customizing ? .home : .glim) } label: {
                    Image(systemName: "slider.horizontal.3").font(.system(size: 13))
                        .foregroundStyle(customizing ? Accent.now : Tokens.textMuted)
                        .frame(width: 28, height: 28).contentShape(Circle())
                }
                .buttonStyle(.plain).help("Customize Glim and the pill").accessibilityLabel("Customize")
            }
            .padding(3)
            .background(Capsule().fill(Tokens.ink2))
            .overlay(Capsule().strokeBorder(Tokens.line))
            Button { withAnimation(.easeOut(duration: 0.15)) { model.pinned.toggle() }; Sounds.play(.tap) } label: {
                Image(systemName: model.pinned ? "pin.fill" : "pin").font(.system(size: 12))
                    .foregroundStyle(model.pinned ? Accent.now : Tokens.textMuted)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Tokens.ink2)).overlay(Circle().strokeBorder(Tokens.line))
            }
            .buttonStyle(.plain).help(model.pinned ? "Let it close again" : "Keep it open").accessibilityLabel("Pin")
        }
        .frame(maxWidth: .infinity)
    }
}

/// A page's room: the island is only as big as a page needs, so a page with more to show scrolls.
struct PageScroll<Content: View>: View {
    var on: Bool
    @ViewBuilder var content: Content

    var body: some View {
        if on, !Rendering.snapshot {
            GeometryReader { geo in
                ScrollView(.vertical, showsIndicators: false) {
                    content.frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .topLeading)
                }
            }
        } else {
            content
        }
    }
}

// MARK: Shared pieces

struct Card<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title).font(CoveType.ui(Tokens.Size.xs, .medium)).mutedText()
            }
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: Tokens.Radius.card).fill(Tokens.ink2))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.card).strokeBorder(Tokens.line))
    }
}

struct QuietButton: View {
    let title: String
    var symbol: String?
    var primary = false
    let action: () -> Void

    var body: some View {
        Button { Sounds.play(.tap); action() } label: {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.system(size: 12)) }
                Text(title).font(CoveType.ui(Tokens.Size.sm, .medium))
            }
            .padding(.horizontal, 12)
            .frame(height: 28)
            .foregroundStyle(primary ? Tokens.accentInk : Tokens.textPrimary)
            .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(primary ? Accent.now : Tokens.ink3))
        }
        .buttonStyle(.plain)
    }
}

struct IconButton: View {
    let symbol: String
    var size: CGFloat = 15
    let label: String
    let action: () -> Void

    var body: some View {
        Button { Sounds.play(.tap); action() } label: {
            Image(systemName: symbol).font(.system(size: size)).primaryText().frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct Field: View {
    @EnvironmentObject var model: IslandModel
    let prompt: String
    @Binding var text: String
    let submit: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        TextField(prompt, text: $text)
            .textFieldStyle(.plain)
            .font(CoveType.ui(Tokens.Size.md))
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink3))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.control).strokeBorder(focused ? Accent.now.opacity(0.6) : Tokens.line))
            .focused($focused)
            // The island stays open only while there is something being typed. After Return (or an empty field) the
            // focus is let go, so the island can fold up again when the pointer leaves.
            .onSubmit { Sounds.play(.pop); submit(); text = ""; focused = false; model.holdOpen = false }
            .onChange(of: focused) { model.holdOpen = $0 && !text.isEmpty }
            .onChange(of: text) { new in Sounds.play(.type); model.holdOpen = focused && !new.isEmpty }
            .onDisappear { model.holdOpen = false }
    }
}

struct Empty: View {
    let text: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "water.waves").font(.system(size: 18)).mutedText()
            Text(text).font(CoveType.ui(Tokens.Size.md)).secondaryText()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A row of choices, one selected: a small surface step with a hairline, like the page tabs.
struct Choice<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                Button { if selection != value { Sounds.play(.tap) }; selection = value } label: {
                    Text(title).font(CoveType.ui(Tokens.Size.sm, .medium))
                        .foregroundStyle(selection == value ? Tokens.textPrimary : Tokens.textMuted)
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(selection == value ? Tokens.ink4 : .clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink2))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.control).strokeBorder(Tokens.line))
    }
}

/// An on/off switch in Cove's colours.
struct Switch: View {
    @Binding var isOn: Bool
    var label: String

    var body: some View {
        Button {
            Sounds.play(isOn ? .toggleOff : .toggleOn)
            withAnimation(.easeOut(duration: Tokens.Motion.fast)) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? Accent.now : Tokens.ink4).frame(width: 32, height: 18)
                Circle().fill(isOn ? Tokens.accentInk : Tokens.textSecondary).frame(width: 12, height: 12).padding(.horizontal, 3)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}
