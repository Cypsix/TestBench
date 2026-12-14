import SwiftUI

struct MessagesView: View {
    @ObservedObject private var messages = MessageManager.shared

    @AppStorage("msg.sender") private var sender = "Kasia"
    @AppStorage("msg.group") private var group = ""
    @AppStorage("msg.text") private var text = "Hey, are you coming tonight?"
    @AppStorage("msg.delay") private var delay = 5
    @AppStorage("msg.sound") private var sound = true
    @AppStorage("msg.burstCount") private var burstCount = 5
    @AppStorage("msg.burstGap") private var burstGap = 2

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Notifications")
                        Spacer()
                        Text(messages.permission).foregroundStyle(.secondary)
                    }
                }

                Section("Message") {
                    TextField("From", text: $sender)
                    TextField("Group chat name (optional)", text: $group)
                    TextField("Text", text: $text, axis: .vertical)
                        .lineLimit(2...6)
                    Toggle("Sound", isOn: $sound)
                    Stepper("Send after: \(delay) s", value: $delay, in: 0...600, step: 5)
                }

                Section {
                    Button("Send fake message") { messages.send(current) }
                        .bold()
                        .disabled(sender.trimmingCharacters(in: .whitespaces).isEmpty)
                } footer: {
                    Text("Messages are scheduled by iOS, so they arrive even if you lock the phone or close the app.")
                }

                Section("Several in a row") {
                    Stepper("How many: \(burstCount)", value: $burstCount, in: 2...20)
                    Stepper("Seconds between: \(burstGap)", value: $burstGap, in: 1...30)
                    Button("Send \(burstCount) messages") {
                        messages.sendBurst(current, count: burstCount, gap: burstGap)
                    }
                }

                Section("Quick tests") {
                    quick("Long message", FakeMessage(
                        sender: "Tomek", text: String(repeating: "This is a long message to test scrolling and text wrapping on the watch. ", count: 6),
                        group: "", delay: delay, withSound: sound))
                    quick("Polish letters", FakeMessage(
                        sender: "Łucja", text: "Zażółć gęślą jaźń — ĄĘŁŃÓŚŹŻ ąęłńóśźż",
                        group: "", delay: delay, withSound: sound))
                    quick("Emoji", FakeMessage(
                        sender: "Ola 🌸", text: "😂😂 no way 🔥👍🏽 see you at 8 🍕",
                        group: "", delay: delay, withSound: sound))
                    quick("Group chat", FakeMessage(
                        sender: "Marek", text: "Who's bringing the speaker?",
                        group: "Friday Crew 🎉", delay: delay, withSound: sound))
                    quick("Code / one-time PIN", FakeMessage(
                        sender: "Verify", text: "Your test code is 482913.",
                        group: "", delay: delay, withSound: sound))
                    Button("Missed-call notification only") {
                        messages.postMissedCall(from: "Mama", number: "+48 600 123 456")
                    }
                }

                Section {
                    Button("Clear all test notifications", role: .destructive) { messages.clearAll() }
                    Button("Ask for notification permission again") { messages.requestPermission() }
                }
            }
            .navigationTitle("Fake Messages")
            .onAppear { messages.refreshPermission() }
        }
    }

    private var current: FakeMessage {
        FakeMessage(sender: sender, text: text, group: group, delay: delay, withSound: sound)
    }

    private func quick(_ title: String, _ message: FakeMessage) -> some View {
        Button(title) { messages.send(message) }
    }
}
