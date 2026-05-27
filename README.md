# Tend

A plant care app for iPhone. Tracks your houseplants and garden plants and tells you when to water, feed, prune, repot, rotate, and mist them.

## Requirements

- Xcode 15 or later
- iOS 17+ device or simulator
- `xcodegen` installed (`brew install xcodegen`)

## Setup

1. **Clone the repo**

2. **Generate the Xcode project**
   ```
   xcodegen generate
   ```
   This creates `Tend.xcodeproj` from `project.yml`.

3. **Add your Anthropic API key** (optional — the app works fully without it)
   - Copy `Tend/Resources/Secrets.example.plist` to `Tend/Resources/Secrets.plist`
   - Replace `your-anthropic-api-key-here` with your real key from [console.anthropic.com](https://console.anthropic.com)
   - `Secrets.plist` is gitignored — it will never be committed

4. **Open and run**
   ```
   open Tend.xcodeproj
   ```
   Select your device or simulator, then run (⌘R).

5. **First run**
   - Go to **Settings** to load sample data and enable notifications
   - Add your first plant via the **+** button on the Today or Plants tab

## API key note

The "Identify care needs" feature sends the plant species name to the Anthropic API and receives suggested care intervals. Without a key, tapping the button shows a clear error and the app falls back to the bundled care database. All other features work offline.
