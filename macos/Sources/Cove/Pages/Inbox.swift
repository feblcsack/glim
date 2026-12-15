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

        var body: some View {
            if !settings.glimNotifications {
                setup(title: "Bring notifications to Glim",
                      text: "Messages from WhatsApp, Slack, Mail and the rest show here and in the notch, one small row each.",
                      button: "Turn on") { settings.glimNotifications = true }
            } else if reader.access == false {
                setup(title: "Glim needs Full Disk Access",
                      text: "macOS keeps notifications in a protected file. Add Glim under Privacy & Security → Full Disk Access, then come back. It is read on this Mac only.",
                      button: "Open Settings") { NotificationReader.openFullDiskAccess() }
            } else if reader.items.isEmpty {
                Empty(text: "Nothing new from your apps")
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(reader.items.count) recent").font(CoveType.ui(Tokens.Size.sm, .medium)).mutedText()
                        Spacer()
                        QuietButton(title: "Notification settings", symbol: "bell.slash") { NotificationReader.openNotificationSettings() }
                    }
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 4) {
                            ForEach(reader.items.prefix(30)) { item in
                                Button {
                                    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: item.bundle) {
                                        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                                    }
                                } label: { row(item) }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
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
