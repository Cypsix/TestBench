import SwiftUI

struct CallsView: View {
    @ObservedObject private var calls = CallManager.shared

    @AppStorage("call.name") private var name = "Mama"
    @AppStorage("call.number") private var number = "+48 600 123 456"
    @AppStorage("call.isNumber") private var isNumber = true
    @AppStorage("call.video") private var video = false
    @AppStorage("call.delay") private var delay = 5
    @AppStorage("call.ringTimeout") private var ringTimeout = 30
    @AppStorage("call.autoHangUp") private var autoHangUp = 0
    @AppStorage("call.recents") private var recents = false
    @AppStorage("call.missedNote") private var missedNote = true
    @AppStorage("call.keepAwake") private var keepAwake = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text(statusText).foregroundStyle(statusColor).bold()
                    }
                }

                Section("Who is calling") {
                    TextField("Name", text: $name)
                    TextField("Number or text", text: $number)
                        .keyboardType(isNumber ? .phonePad : .default)
                    Toggle("Treat as phone number", isOn: $isNumber)
                    Toggle("Video call", isOn: $video)
                }

                Section {
                    Stepper("Ring after: \(delay) s", value: $delay, in: 0...120, step: 5)
                    Stepper("Give up ringing after: \(ringTimeout == 0 ? "never" : "\(ringTimeout) s")",
                            value: $ringTimeout, in: 0...60, step: 5)
                    Stepper("Caller hangs up after answer: \(autoHangUp == 0 ? "never" : "\(autoHangUp) s")",
                            value: $autoHangUp, in: 0...300, step: 5)
                } header: {
                    Text("Timing")
                } footer: {
                    Text("Tap Start, then lock the phone or put it away — the watch should buzz when it rings.")
                }

                Section {
                    Toggle("Keep app awake while waiting", isOn: $keepAwake)
                    Toggle("Missed-call notification", isOn: $missedNote)
                    Toggle("Show in Phone › Recents", isOn: $recents)
                } header: {
                    Text("Extras")
                } footer: {
                    Text(keepAwake
                         ? "Keep awake plays silence so a delayed call still rings when the screen is locked."
                         : "Without keep awake, a locked phone may only wait about 25 s before iOS pauses the app.")
                }

                Section {
                    switch calls.state {
                    case .idle:
                        Button("Start fake call") { start() }
                            .bold()
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    case .scheduled:
                        Button("Cancel", role: .destructive) { calls.cancelScheduled() }
                    case .ringing:
                        Button("Caller gives up (missed call)") { calls.callerHangsUp() }
                        Button("Decline from phone", role: .destructive) { calls.endFromPhone() }
                    case .active:
                        Button("Caller hangs up") { calls.callerHangsUp() }
                        Button("Hang up from phone", role: .destructive) { calls.endFromPhone() }
                    }
                }

                Section("Quick tests") {
                    quick("Unknown number", name: "+48 512 000 999", number: "+48 512 000 999", isNumber: true, video: false)
                    quick("Very long name", name: "Bartholomew Alexander Wiśniewski-Kowalczyk (Work)", number: "+48 601 222 333", isNumber: true, video: false)
                    quick("Polish letters", name: "Łukasz Żółć", number: "+48 700 800 900", isNumber: true, video: false)
                    quick("Video call", name: "Ania", number: "ania.video", isNumber: false, video: true)
                    quick("Emoji name", name: "Babcia 👵❤️", number: "+48 690 111 222", isNumber: true, video: false)
                }
                .disabled(calls.state != .idle)
            }
            .navigationTitle("Fake Calls")
        }
    }

    private var statusText: String {
        calls.state == .idle ? "Idle" : "\(calls.state.rawValue) · \(calls.callerName)"
    }

    private var statusColor: Color {
        switch calls.state {
        case .idle: return .secondary
        case .scheduled: return .orange
        case .ringing: return .green
        case .active: return .blue
        }
    }

    private func start() {
        calls.startFakeCall(FakeCallSettings(
            callerName: name,
            handle: number,
            isPhoneNumber: isNumber,
            hasVideo: video,
            delay: delay,
            ringTimeout: ringTimeout,
            autoHangUpAfterAnswer: autoHangUp,
            showInRecents: recents,
            missedCallNotification: missedNote,
            keepAwake: keepAwake))
    }

    private func quick(_ title: String, name: String, number: String, isNumber: Bool, video: Bool) -> some View {
        Button(title) {
            self.name = name
            self.number = number
            self.isNumber = isNumber
            self.video = video
            start()
        }
    }
}
