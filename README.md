# ScoutDog Pressure Lab

Can you make the same putt when something is on the line? A putting game that
reads your pulse through the iPhone camera, using the Presage SmartSpectra SDK.

Make five putts in a row, then take **the Reset**: step away, face the camera
and stand still while it reads your pulse. Walk back, rebuild your stance and
putt five more. Miss one and you're back to zero. At the end you see your best
streak, how you did on the first putt after each Reset, and what your pulse did
as the streak grew. The rules are in
[docs/game-design.md](docs/game-design.md).

## Run it

1. Get an API key at https://physiology.presagetech.com.
2. `cp Secrets.example.xcconfig Secrets.xcconfig` and put the key in it. Git ignores that file.
3. Open `PressureLab.xcodeproj` in Xcode, choose your own signing team, and run on an iPhone with iOS 17 or later.

Stand the phone upright at about face height in even light, about arm's length
away. (The screens also fit landscape and a foldable, but a pulse reading has only
been tried upright.) A hat, glasses or poor light can make it harder to read. Fit
your head and shoulders to the outline; it turns green when the SDK is happy
with your position, and the timer starts then. Stay still while it reads.

The simulator has no camera. To look around there with a made-up pulse, launch
with `-simulatedPulse 70`. The screen says it is simulated, and none of that
code is in a phone build.

Logic tests: `cd PressureCore && swift test`

## Where the SDK is used

`PressureLab/PulseMeter.swift` is the only file that talks to SmartSpectra. It
asks for `.pulseRate`, waits out the 12-second warm-up, and passes on readings.
`PressureCore` decides which are good enough: stable, at least 40 confidence,
within the rated 40 to 110 BPM, three in a row. Otherwise the Reset says "No
reading".

## Consent and data

- **Consent:** the camera is off until you tap Start and allow it. It comes on for the calm reading and at each Reset, and is off while you putt.
- **Apple Watch, if you ask:** Compare on the summary, or "Get it from Health" in the camera test, reads heart rate from Apple Health after you allow it. The watch's numbers are shown and not saved.
- **Storage:** scores, pulse numbers and your nerves rating are saved in one file on the phone, left out of backups. No video is saved.
- **Sharing:** the app sends none of it anywhere. Presage's SDK contacts Presage to check the API key and report usage, so it needs a connection. Its optional telemetry is turned off. [Presage's privacy policy](https://api.physiology.presagetech.com/privacypolicy) applies to the SDK and is linked on the home screen.
- **Keeping and deleting:** rounds stay until you delete them, one at a time or all at once from the home screen, or delete the app.

For fun and general wellness only, not medical use. A pulse rises from walking
and bending as well as nerves, so the app says "elevated" and not "nervous".

## Credits

Built for the [Presage challenge on DEV](https://dev.to/challenges/presage-2026-12-09).
ScoutDog is an existing golf project; this game is new and shares no code with
it. The code was written with Claude Code. Pulse readings come from Presage's
SmartSpectra SDK.

## License

Free to use, change and share for noncommercial purposes, under the
[PolyForm Noncommercial License 1.0.0](LICENSE.md). Selling it or using it
commercially needs separate permission. The license doesn't cover the ScoutDog
name, logo or app icon as branding for another app; see [NOTICE](NOTICE).
Presage's SDK has its own terms.
