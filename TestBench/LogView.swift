import SwiftUI

struct LogView: View {
    @ObservedObject private var log = EventLog.shared

    var body: some View {
        NavigationStack {
            Group {
                if log.entries.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "list.bullet.rectangle").font(.largeTitle)
                        Text("Nothing yet").font(.headline)
                        Text("Start a fake call or message. Answers, declines, dismissals and replies from the watch show up here.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                } else {
                    List(log.entries) { entry in
                        HStack(alignment: .top, spacing: 10) {
                            Text(log.time(entry.date))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text(entry.text)
                                .font(.callout)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Log")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear") { log.clear() }
                        .disabled(log.entries.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: log.exportText)
                        .disabled(log.entries.isEmpty)
                }
            }
        }
    }
}
