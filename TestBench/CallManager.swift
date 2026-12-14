import Foundation
import CallKit
import AVFoundation
import UIKit

/// Everything you can change about one fake call.
struct FakeCallSettings {
    var callerName: String
    var handle: String              // phone number or any text
    var isPhoneNumber: Bool
    var hasVideo: Bool
    var delay: Int                  // seconds before it starts ringing
    var ringTimeout: Int            // 0 = ring until someone answers/declines
    var autoHangUpAfterAnswer: Int  // 0 = stay in the call until you end it
    var showInRecents: Bool         // put it in the Phone app's Recents list
    var missedCallNotification: Bool
    var keepAwake: Bool
}

/// Makes the iPhone show a real system incoming-call screen (CallKit),
/// exactly like WhatsApp or Messenger calls do. Nobody is actually calling:
/// there is no audio, no network, nothing leaves the phone.
final class CallManager: NSObject, ObservableObject, CXProviderDelegate {
    static let shared = CallManager()

    enum State: String {
        case idle = "Idle"
        case scheduled = "Waiting to ring"
        case ringing = "Ringing"
        case active = "In call"
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var callerName: String = ""

    private let provider: CXProvider
    private let controller = CXCallController()
    private var callID: UUID?
    private var settings: FakeCallSettings?
    private var callStartedAt: Date?

    private var pendingRing: DispatchWorkItem?
    private var ringTimeoutWork: DispatchWorkItem?
    private var hangUpWork: DispatchWorkItem?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    private var log: EventLog { EventLog.shared }

    override init() {
        provider = CXProvider(configuration: CallManager.makeConfiguration(showInRecents: false))
        super.init()
        provider.setDelegate(self, queue: nil) // nil = main queue
    }

    private static func makeConfiguration(showInRecents: Bool) -> CXProviderConfiguration {
        let config = CXProviderConfiguration()
        config.supportsVideo = true
        config.maximumCallGroups = 1
        config.maximumCallsPerCallGroup = 1
        config.supportedHandleTypes = [.phoneNumber, .generic]
        config.includesCallsInRecents = showInRecents
        return config
    }

    // MARK: - Buttons in the app

    func startFakeCall(_ newSettings: FakeCallSettings) {
        guard state == .idle else {
            log.add("Call: a fake call is already going — end or cancel it first")
            return
        }
        settings = newSettings
        callerName = newSettings.callerName
        provider.configuration = CallManager.makeConfiguration(showInRecents: newSettings.showInRecents)

        if newSettings.delay <= 0 {
            ring()
            return
        }

        state = .scheduled
        beginBackgroundTime()
        if newSettings.keepAwake { KeepAwake.shared.start() }
        log.add("Call: \(newSettings.callerName) will ring in \(newSettings.delay) s — you can lock the phone now")

        let work = DispatchWorkItem { [weak self] in self?.ring() }
        pendingRing = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(newSettings.delay), execute: work)
    }

    /// Cancel a call that is still waiting to ring.
    func cancelScheduled() {
        guard state == .scheduled else { return }
        log.add("Call: cancelled before it rang")
        resetState()
    }

    /// Pretend the other person hung up (works while ringing or in the call).
    func callerHangsUp() {
        guard let id = callID, state == .ringing || state == .active else { return }
        let wasRinging = state == .ringing
        provider.reportCall(with: id, endedAt: Date(), reason: .remoteEnded)
        log.add(wasRinging ? "Call: caller gave up before you answered" : "Call: caller hung up")
        if wasRinging { postMissedCallIfWanted() }
        resetState()
    }

    /// Hang up from the phone, the same as pressing the red button.
    func endFromPhone() {
        guard let id = callID else { return }
        let transaction = CXTransaction(action: CXEndCallAction(call: id))
        controller.request(transaction) { [weak self] error in
            if let error = error {
                self?.log.add("Call: could not end — \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Ringing

    private func ring() {
        guard let s = settings else { return }
        pendingRing = nil

        let id = UUID()
        callID = id

        let update = CXCallUpdate()
        let handleValue = s.handle.trimmingCharacters(in: .whitespaces).isEmpty ? s.callerName : s.handle
        update.remoteHandle = CXHandle(type: s.isPhoneNumber ? .phoneNumber : .generic, value: handleValue)
        update.localizedCallerName = s.callerName
        update.hasVideo = s.hasVideo
        update.supportsHolding = false
        update.supportsGrouping = false
        update.supportsUngrouping = false
        update.supportsDTMF = false

        provider.reportNewIncomingCall(with: id, update: update) { [weak self] error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let error = error {
                    self.log.add("Call: iOS did not show the call — \(CallManager.explain(error))")
                    self.resetState()
                    return
                }
                self.state = .ringing
                self.log.add("Call: RINGING — \(s.callerName) (\(s.hasVideo ? "video" : "audio"))")

                if s.ringTimeout > 0 {
                    let work = DispatchWorkItem { [weak self] in self?.ringTimedOut() }
                    self.ringTimeoutWork = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(s.ringTimeout), execute: work)
                }
            }
        }
    }

    private func ringTimedOut() {
        guard let id = callID, state == .ringing, let s = settings else { return }
        provider.reportCall(with: id, endedAt: Date(), reason: .unanswered)
        log.add("Call: nobody answered in \(s.ringTimeout) s — counted as missed")
        postMissedCallIfWanted()
        resetState()
    }

    private func postMissedCallIfWanted() {
        guard let s = settings, s.missedCallNotification else { return }
        MessageManager.shared.postMissedCall(from: s.callerName, number: s.handle)
    }

    private static func explain(_ error: Error) -> String {
        if let callError = error as? CXErrorCodeIncomingCallError {
            switch callError.code {
            case .filteredByDoNotDisturb:
                return "blocked by Focus / Do Not Disturb"
            case .filteredByBlockList:
                return "this number is on your blocked list"
            case .callUUIDAlreadyExists:
                return "a call with this ID already exists"
            default:
                break
            }
        }
        return error.localizedDescription
    }

    // MARK: - Cleanup

    private func resetState() {
        pendingRing?.cancel(); pendingRing = nil
        ringTimeoutWork?.cancel(); ringTimeoutWork = nil
        hangUpWork?.cancel(); hangUpWork = nil
        KeepAwake.shared.stop(releaseSession: state != .active) // during a real (fake) call CallKit owns the audio
        endBackgroundTime()
        callID = nil
        callStartedAt = nil
        state = .idle
    }

    private func beginBackgroundTime() {
        endBackgroundTime()
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "FakeCallDelay") { [weak self] in
            self?.endBackgroundTime()
        }
    }

    private func endBackgroundTime() {
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }

    // MARK: - CallKit tells us what the user (or the watch) did

    func providerDidReset(_ provider: CXProvider) {
        log.add("Call: CallKit was reset by iOS")
        resetState()
    }

    func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        guard action.callUUID == callID, let s = settings else { action.fail(); return }
        ringTimeoutWork?.cancel(); ringTimeoutWork = nil
        KeepAwake.shared.stop(releaseSession: false) // CallKit owns the audio now
        state = .active
        callStartedAt = Date()
        log.add("Call: ANSWERED (from the watch, lock screen or banner)")
        action.fulfill()

        if s.autoHangUpAfterAnswer > 0 {
            let work = DispatchWorkItem { [weak self] in self?.callerHangsUp() }
            hangUpWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(s.autoHangUpAfterAnswer), execute: work)
        }
    }

    func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        guard action.callUUID == callID else { action.fail(); return }
        if state == .ringing {
            log.add("Call: DECLINED (from the watch, lock screen or banner)")
        } else {
            let seconds = callStartedAt.map { Int(Date().timeIntervalSince($0)) } ?? 0
            log.add("Call: HUNG UP by you after \(seconds) s")
        }
        action.fulfill()
        resetState()
    }

    func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
        log.add("Call: mute \(action.isMuted ? "ON" : "OFF")")
        action.fulfill()
    }

    func provider(_ provider: CXProvider, perform action: CXSetHeldCallAction) {
        log.add("Call: hold \(action.isOnHold ? "ON" : "OFF")")
        action.fulfill()
    }

    func provider(_ provider: CXProvider, timedOutPerforming action: CXAction) {
        log.add("Call: iOS timed out waiting for \(type(of: action))")
    }

    func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
        log.add("Call: call audio started (silent — nobody is really there)")
    }

    func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
        log.add("Call: call audio stopped")
    }
}
