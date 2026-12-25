# ScoutDog Pressure Lab: game design

Approved 2026-12-24.

**Goal:** make 10 putts in a row. A miss sends you back to zero.

1. **Calm reading.** Facing the phone before the first putt, until there are 10 good readings, for up to 75 seconds.
2. **Before each putt,** face the phone. It shows the stakes ("Putt 8 of 10. Miss and you lose 7.") and how far your pulse is above calm.
3. **Putt.** The camera is off.
4. **Tap MADE or MISSED.** The streak grows, or drops to zero.
5. **Summary.** Best streak, pulse at each putt, makes when calm against makes when elevated, the putt with the highest pulse, and your own 1 to 5 nerves rating.

**Rules**
- No good reading after 20 seconds: you may putt anyway, and that putt says "no reading". Never a made-up number.
- Walking and bending raise a pulse too, so the app says "elevated", never "nervous". No medical claims.
- Results stay on the phone and can be deleted. No video is saved. SDK telemetry is off.

**Not in this version:** Android, web, accounts, leaderboards, automatic putt detection.
