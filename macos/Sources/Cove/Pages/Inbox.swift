// SPDX-License-Identifier: GPL-3.0-or-later
// The Inbox: what other apps notified you about, brought to Glim. One row each, newest first.

import SwiftUI

struct InboxPage: View {
    @EnvironmentObject var model: IslandModel
    @ObservedObject var settings = Settings.shared

    var body: some View {
        Inbox(reader: model.notifications)
    }

    private struct Inbox: View {
        @ObservedObject var reader: NotificationReader
        @ObservedObject var settings = Settings.shared
        @ObservedObject var mute = NotificationMute.shared
        @State private var tab: Tab = .all
        @State private var open: Int64?

        enum Tab: String, CaseIterable, Identifiable {
            case all, mail
            var id: String { rawValue }
            var name: String { self == .all ? "All" : "Email" }
        }

        var body: some View {
            if !settings.glimNotifications {
                setup(title: "Bring notifications to Glim",
                      text: "Messages from WhatsApp, Slack, Mail and the rest show here and in the notch, one small row each.",
                      button: "Turn on") { settings.glimNotifications = true }
            } else if reader.access == false {
                setup(title: "Glim needs Full Disk Access",
                      text: "macOS keeps notifications in a protected file. Add Glim under Privacy & Security → Full Disk Access, then come back. It is read on this Mac only.",
                      button: "Open Settings") { NotificationReader.openFullDiskAccess() }
            } else {
                content
            }
        }

        private var shown: [InboxItem] { tab == .mail ? reader.items.filter(\.isMail) : reader.items }

        @ViewBuilder
        private var content: some View {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    ForEach(Tab.allCases) { t in
                        let count = t == .mail ? reader.items.filter(\.isMail).count : reader.items.count
                        Button { Sounds.play(.tap); tab = t; open = nil } label: {
                            HStack(spacing: 5) {
                                Image(systemName: t == .mail ? "envelope" : "bell").font(.system(size: 11))
                                Text(t.name).font(CoveType.ui(Tokens.Size.sm, .medium))
                                Text("\(count)").font(CoveType.figure(Tokens.Size.xs)).opacity(0.7)
                            }
                            .foregroundStyle(tab == t ? Tokens.accentInk : Tokens.textSecondary)
                            .padding(.horizontal, 10).frame(height: 26)
                            .background(Capsule().fill(tab == t ? Accent.now : Tokens.ink2))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Menu {
                        Button("For 30 minutes") { mute.mute(for: 30) }
                        Button("For 1 hour") { mute.mute(for: 60) }
                        Button("For 3 hours") { mute.mute(for: 180) }
                        Button("Until tomorrow morning") { mute.untilTomorrow() }
                        Button("Until I unmute") { mute.mute(for: nil) }
                        Divider()
                        Toggle("Mute email only", isOn: $mute.mail)
                        if mute.allMuted { Button("Unmute") { mute.unmute() } }
                        Button("Notification settings…") { NotificationReader.openNotificationSettings() }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mute.allMuted || mute.mail ? "bell.slash.fill" : "bell.slash").font(.system(size: 11))
                            Text(mute.allMuted ? mute.label : mute.mail ? "Email muted" : "Mute").font(CoveType.ui(Tokens.Size.sm, .medium))
                        }
                        .foregroundStyle(mute.allMuted || mute.mail ? Tokens.warn : Tokens.textSecondary)
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                }
                if shown.isEmpty {
                    Empty(text: tab == .mail ? "No email notifications yet. Turn on notifications for your mail app and they collect here" : "Nothing new from your apps")
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 4) {
                            ForEach(shown.prefix(30)) { item in
                                if item.isMail && open == item.id {
                                    reader(item)
                                } else {
                                    Button {
                                        if item.isMail { open = item.id } else { launch(item.bundle) }
                                    } label: { row(item) }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button(mute.apps.contains(item.bundle) ? "Unmute \(item.app)" : "Mute \(item.app)") { mute.toggle(app: item.bundle) }
                                        Button("Open \(item.app)") { launch(item.bundle) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        private func launch(_ bundle: String) {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
        }

        /// An email notification opened: who, the subject and what the notification carries of the message.
        private func reader(_ item: InboxItem) -> some View {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if let icon = NotificationReader.icon(item.bundle) { Image(nsImage: icon).resizable().frame(width: 22, height: 22) }
                    Text(item.app).font(CoveType.ui(Tokens.Size.xs, .medium)).mutedText()
                    Spacer()
                    Text(item.date.formatted(date: .abbreviated, time: .shortened)).font(CoveType.figure(Tokens.Size.xs)).mutedText()
                    IconButton(symbol: "xmark", size: 11, label: "Close") { open = nil }
                }
                Text(item.title.isEmpty ? "(no subject)" : item.title).font(CoveType.ui(Tokens.Size.md, .medium)).primaryText()
                    .fixedSize(horizontal: false, vertical: true)
                if !item.body.isEmpty {
                    Text(item.body).font(CoveType.ui(Tokens.Size.sm)).secondaryText().textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 6) {
                    QuietButton(title: "Open \(item.app)", symbol: "arrow.up.right", primary: true) { launch(item.bundle) }
                    QuietButton(title: mute.apps.contains(item.bundle) ? "Unmute" : "Mute \(item.app)", symbol: "bell.slash") { mute.toggle(app: item.bundle) }
                }
                Text("Shows what the notification carries: the sender, subject and the start of the message.").font(CoveType.ui(9)).mutedText()
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink2))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.control).strokeBorder(Accent.now.opacity(0.5)))
        }

        private func row(_ item: InboxItem) -> some View {
            HStack(spacing: 10) {
                if let icon = NotificationReader.icon(item.bundle) {
                    Image(nsImage: icon).resizable().frame(width: 22, height: 22)
                } else {
                    Image(systemName: "bell").frame(width: 22, height: 22).mutedText()
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title.isEmpty ? item.app : item.title).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText().lineLimit(1)
                    if !item.body.isEmpty { Text(item.body).font(CoveType.ui(Tokens.Size.sm)).secondaryText().lineLimit(1) }
                }
                Spacer(minLength: 8)
                if mute.apps.contains(item.bundle) { Image(systemName: "bell.slash").font(.system(size: 10)).mutedText() }
                Text(item.date.formatted(date: .omitted, time: .shortened)).font(CoveType.figure(Tokens.Size.xs)).mutedText()
            }
            .padding(.horizontal, 10).frame(height: 40)
            .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink2))
            .contentShape(Rectangle())
        }

        private func setup(title: String, text: String, button: String, action: @escaping () -> Void) -> some View {
            VStack(spacing: 10) {
                Image(systemName: "bell").font(.system(size: 20)).foregroundStyle(Accent.now)
                Text(title).font(CoveType.ui(Tokens.Size.lg, .medium)).primaryText()
                Text(text).font(CoveType.ui(Tokens.Size.sm)).secondaryText().multilineTextAlignment(.center).frame(maxWidth: 360)
                QuietButton(title: button, primary: true, action: action)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
