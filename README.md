# ScoutDog Pressure Lab

Can you make the same putt when something is on the line? A putting game that
reads your pulse through the iPhone camera, using the Presage SmartSpectra SDK.

**So far:** a pulse test, to find out where the phone has to be for a steady
reading at putting distance. The game is not built yet.

## Run it

1. Get an API key at https://physiology.presagetech.com.
2. `cp Secrets.example.xcconfig Secrets.xcconfig` and put the key in it. Git ignores that file.
3. Open `PressureLab.xcodeproj` in Xcode, choose your own signing team, and run on an iPhone with iOS 17 or later. The simulator has no camera.

Logic tests: `cd PressureCore && swift test`

## Consent and data

The camera is off until you tap Start and allow it. The app saves no video and
no readings: results stay in memory until you close it. The SDK measures on the
phone and contacts Presage to check the API key; its optional telemetry is
turned off here. For general wellness and fun only, not medical use.
