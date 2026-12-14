import Foundation

/// A simple on-screen log, so you can see what the phone (and the watch) did.
/// Everything the app does, and every button you press on the watch, ends up here.
final class EventLog: ObservableObject {
    static let shared = EventLog()

    struct Entry: Identifiable {
        let id = UUID()
        let date: Date
        let text: String
    }

    @Published private(set) var entries: [Entry] = []

    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    func add(_ text: String) {
        let work = {
            self.entries.insert(Entry(date: Date(), text: text), at: 0)
            if self.entries.count > 300 {
                self.entries.removeLast(self.entries.count - 300)
            }
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
        print("[TestBench] \(text)")
    }

    func clear() {
        entries.removeAll()
    }

    func time(_ date: Date) -> String {
        formatter.string(from: date)
    }

    /// Oldest first, ready to paste into a chat or a bug note.
    var exportText: String {
        entries.reversed()
            .map { "\(time($0.date))  \($0.text)" }
            .joined(separator: "\n")
    }
}
