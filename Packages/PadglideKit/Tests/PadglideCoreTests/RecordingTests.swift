import Foundation
import Testing
@testable import PadglideCore

private func temporaryFolder() -> URL {
    FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
}

/// Observes the inputs one after the other, a hundredth of a second apart.
private func recorder(
    opening state: InputState = InputState(), aspectRatio: Double = 1.6, timeLimit: TimeInterval = 600,
    observing inputs: [EngineInput]
) -> InputRecorder {
    var recorder = InputRecorder(aspectRatio: aspectRatio, opening: state, at: 0, timeLimit: timeLimit)
    for (index, input) in inputs.enumerated() { recorder.add(input, at: Double(index + 1) * 0.01) }
    return recorder
}

// MARK: The file

@Test func recordingFileRoundTrips() throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let steps: [Step] = [
        .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up,
        .down(0.5, 0.95), .wait(0.1), .up,
        .key, .down(0.95, 0.3), .mouse(true), .mouse(false), .up, .mods([]),
    ]
    let recording = recorder(observing: inputs(steps)).recording
    let events = recording.replay(config: .standard)
    #expect(outline(events, .standard) == [
        "armed", "began volume", "slide volume", "ended volume",
        "armed", "began playPause", "fire playPause", "ended playPause",
    ])

    let file = try RecordingStore(directory: folder).save(recording, startedAt: .now)
    let restored = try JSONDecoder().decode(Recording.self, from: Data(contentsOf: file))
    #expect(restored.aspectRatio == 1.6)
    #expect(restored.inputs == recording.inputs)
    #expect(restored.replay(config: .standard) == events)
}

@Test func recordingFileCarriesTheLocalTime() throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = RecordingStore(directory: folder, timeZone: try #require(TimeZone(identifier: "Europe/Berlin")))
    let recording = Recording(aspectRatio: 1.6, inputs: [])
    // 2026-12-25 23:04:05 UTC
    let date = Date(timeIntervalSince1970: 1_798_239_845)

    let first = try store.save(recording, startedAt: date)
    #expect(first.lastPathComponent == "2026-12-26_00-04-05.json")
    // Nothing is overwritten.
    let second = try store.save(recording, startedAt: date)
    #expect(second.lastPathComponent == "2026-12-26_00-04-05-2.json")
    #expect(FileManager.default.fileExists(atPath: first.path(percentEncoded: false)))
}

@Test func failedSaveThrows() throws {
    let file = temporaryFolder()
    try Data().write(to: file)
    defer { try? FileManager.default.removeItem(at: file) }
    // A file is where the folder should be.
    #expect(throws: (any Error).self) {
        try RecordingStore(directory: file).save(Recording(aspectRatio: 1.6, inputs: []), startedAt: .now)
    }
}

// MARK: The opening

@Test func recordingOpensWithTheHeldModifiersAndAnEmptyTrackpad() {
    var state = InputState()
    #expect(state.openingInputs == [.modifiers([]), .frame(TouchFrame(time: 0, touches: []))])

    state.apply(.modifiers([.command, .option]))
    state.apply(.frame(TouchFrame(time: 7, touches: [])))
    #expect(state.openingInputs == [.modifiers([.command, .option]), .frame(TouchFrame(time: 7, touches: []))])
}

/// An empty frame would turn a resting finger into one that lands.
@Test func recordingDoesNotLiftAFingerThatIsDown() {
    var state = InputState()
    state.apply(.frame(TouchFrame(time: 7, touches: [Touch(id: 1, x: 0.5, y: 0.5)])))
    #expect(state.openingInputs == [.modifiers([])])
}

@Test func recordingOpensWithAPressedButton() {
    var state = InputState()
    state.apply(.mouseButton(isDown: true))
    #expect(state.openingInputs.contains(.mouseButton(isDown: true)))
    state.apply(.mouseButton(isDown: false))
    #expect(state.openingInputs == InputState().openingInputs)
}

@Test func stateCombinesKeysAndFingers() {
    var keys = InputState()
    keys.apply(.modifiers(.shift))
    keys.apply(.mouseButton(isDown: true))
    let frame = TouchFrame(time: 7, touches: [Touch(id: 1, x: 0.5, y: 0.5)])
    let state = InputState(keysOf: keys, frame: frame)
    #expect(state.modifiers == .shift)
    #expect(state.isButtonDown)
    #expect(state.frame == frame)
}

/// Whatever came before, the replay recognises what the running engine recognised from the start of the recording on.
@Test(arguments: [
    [Step.mods(.command)],
    [.mods(.command), .mouse(true)],
    [.mods(.option), .down(0.5, 0.5), .up],
])
func replayStartsFromTheSameState(earlier: [Step]) {
    let steps = earlier + [.down(0.95, 0.3), .move(to: 0.95, 0.6), .up, .mouse(false), .mods(.command), .down(0.5, 0.95), .up]
    let all = inputs([.up] + steps)
    let start = inputs([.up] + earlier).count

    let engine = GestureEngine(config: .standard, aspectRatio: 1.6)
    var state = InputState()
    for input in all[..<start] {
        _ = engine.handle(input)
        state.apply(input)
    }
    let live = all[start...].flatMap(engine.handle)
    #expect(!live.isEmpty)
    #expect(recorder(opening: state, observing: Array(all[start...])).recording.replay(config: .standard) == live)
}

// MARK: The time limit

@Test func recordingIsCutOffAtTheTimeLimit() {
    #expect(InputRecorder.timeLimit == 600)
    var recorder = InputRecorder(aspectRatio: 1.6, opening: InputState(), at: 100)
    let opening = recorder.recording.inputs.count
    recorder.add(.keyDown, at: 699.9)
    #expect(!recorder.isOver(at: 699.9))
    #expect(recorder.recording.inputs.count == opening + 1)

    recorder.add(.keyDown, at: 700)
    #expect(recorder.isOver(at: 700))
    #expect(recorder.recording.inputs.count == opening + 1)
}

@Test func recorderTellsTheElapsedTime() {
    let recorder = InputRecorder(aspectRatio: 1.6, opening: InputState(), at: 100)
    #expect(recorder.elapsed(at: 100) == 0)
    #expect(recorder.elapsed(at: 112.5) == 12.5)
    #expect(recorder.elapsed(at: 5000) == 600)
}
