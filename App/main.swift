import AppKit

if CommandLine.arguments.contains("--check-input") {
    CoreAudioInput().checkInput()
    dispatchMain()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
