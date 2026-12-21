<img style="display:inline-block;" src="LOGO.png" alt="KBPulse" width="100" height="100">
# KBPulse
Pulse the backlight on your Mac keyboard

<a href="https://www.youtube.com/watch?v=0plJtiXuT0U">Demo</a>

## Compatibility
KBPulse should work on any MacBook running a version of macOS that has CoreBrightness.framework. I've confirmed that CoreBrightness exists in 10.13+, and probably even before then.

This has been tested on select MacBook hardware. CoreBrightness support varies by Mac model and macOS version.

## Installation and use
Open `KBPulse.app` in Finder. The app has Configure and Stats tabs. In Configure, choose a profile, paste or edit its JSON, then click **Save profile**. Both Control and Command shortcuts work in the JSON editor. Use **＋** to start a new profile; new profiles are numbered `Custom1`, `Custom2`, and so on. Double-click a profile tab to rename it. The **start** button runs the selected animation; it changes to **stop** while running. Closing the window or pressing Control+Q hides the configurator and leaves KBPulse in the menu bar. Use the menu bar item to show the window or quit the app.

Profiles live in `KBPulse.app/Contents/Resources/Profiles`, so copying the app bundle carries its profiles with it. The bundle must be writable for profile changes to persist. If macOS or your install location makes it read-only, move the app to a writable folder (such as Applications in your user account) before saving.

## Building
The Xcode project is configured as a macOS application target. Open `KBPulse.xcodeproj` in Xcode and build the KBPulse scheme. A ready-to-open `KBPulse.app` is included at the project root.

KBPulse uses Apple's private CoreBrightness framework. Keyboard backlight access depends on the Mac model and macOS version; the project has been tested on select MacBook hardware.

## Profile format
Each profile is JSON with a nonempty `Animations` array. Every animation needs `Brightness` from 0 to 1, `Fade Duration` in milliseconds, and `Delay` in milliseconds. `Name` is used as the profile's tab name. See `PROFILES.md` for field details.

### Yawn.json
```json
{
  "Author" : "EthanRDoesMC",
  "Version" : "1.0.0",
  "Homepage" : "https:\/\/ethanrdoesmc.com\/",
  "Preview Image URL" : " ",
  "Animations" : [
    {
      "Description" : "Fades the keyboard to full brightness",
      "Name" : "Fade In",
      "Fade Duration" : 2500,
      "Brightness" : 1,
      "Delay" : 0
    },
    {
      "Description" : "Fades the keyboard to off",
      "Name" : "Fade Out",
      "Fade Duration" : 2500,
      "Brightness" : 0,
      "Delay" : 0
    }
  ],
  "Name" : "Yawn (default)",
  "Description" : "A calm, breath-like animation that somewhat resembles the sleep indicator on older MacBooks."
}
```
