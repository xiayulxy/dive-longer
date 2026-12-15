# Dive Longer

**Same credits. More Skydive.**

Use a keyboard shortcut or a remote button to dictate on demand, so Skydive spends less time listening between tasks. Hold to talk, release to review, then tap to send.

**English** · [简体中文](README.zh-CN.md) · [Developer notes (中文)](docs/Development.md) · [MIT](LICENSE)

Reading a page in your browser? Hold your shortcut, wait for the prompt and say “Copy the second paragraph.” Release the shortcut to review the text. Tap once to send it to Skydive. Leave the text box open while you read the result, then hold again to follow up.

<p align="center"><img src="docs/settings.png" alt="Dive Longer keyboard, remote and dictation settings" width="540"></p>

## Interface language

Dive Longer follows your macOS language preferences and supports English and Simplified Chinese. To set a language just for this app, add Dive Longer under **System Settings → General → Language & Region → Applications**, choose a language, then quit and reopen the app. This leaves your input method and Skydive language unchanged.

## Get started

Dive Longer is an independent macOS menu bar app. You need a Mac with access to Skydive. The build targets macOS 13 or later. Skydive has its own system requirements.

1. Open Skydive from ChatGPT, complete setup, select text mode, then hide the composer and leave Skydive running.
2. Build from source using the commands below, or move **Dive Longer.app** to Applications before opening it. Click the waveform in the menu bar to reopen settings.
3. Click **Permissions** and grant Dive Longer Accessibility access. It needs this to find the text box, use Skydive menus and simulate keypresses. Terminal permissions may differ from app permissions.
4. Select **Test shortcuts without dictating or sending**. Try holding, tapping and double tapping. Uncheck the box or close settings to leave test mode.
5. If your input method supports hold-Fn dictation, test it in a regular text field first. Otherwise, turn off **Use Fn for dictation** and type or use your own dictation key.

### Keyboard

The default shortcut is **Control + Option + D** (⌃⌥D). To tap, briefly press and release the combination. To dictate, keep holding until you see “Speak now.” This means Dive Longer has sent the Fn keypress. Check your input method for confirmation that it is listening.

| Gesture | Result |
| --- | --- |
| Hold for about 0.4 seconds | Open or focus an empty text box and trigger dictation if Fn is enabled. |
| Release | Release Fn. Wait for transcription to finish and review the draft. |
| Tap | Send a nonempty draft in the focused composer. If hidden, open the composer. |
| Double tap | Hide an idle, empty composer. During dictation this ends input without submitting. |

Click the shortcut to record a new one. Use F1–F20 or combine a letter, number or Space with at least one of Control, Option or Command. Press Esc to cancel. Avoid system and app shortcuts. A successfully registered global shortcut can still override an app shortcut.

### Remotes and programmable buttons

Map a button to an unused key such as F13 in your device's mapping software. Enable **Remote button** in Dive Longer and choose the same key. Use different bindings to keep both inputs active.

- **Separate press and release events**. Choose **Hold to talk** for the same controls as the keyboard.
- **One brief keystroke per press**. Choose **Tap in steps**. Starting with a hidden or empty composer, tap to start dictation, tap to stop, then tap to send once the text settles. A tap with an existing focused draft sends it.
- **Xiaomi Bluetooth remotes**. Use a mapper such as SayAll. Check for a hold in test mode. If you only see taps, choose step mode. Avoid having two apps handle the same key.

Dive Longer identifies inputs by shortcut. It does not read serial numbers or pair Bluetooth devices. You can use all keyboard controls without a remote.

## Build from source

Install Xcode Command Line Tools with Swift 5.9 or later on your Mac. From the project root, run the following commands.

```sh
./Tools/test.sh
./Tools/build.sh
open "dist/Dive Longer.app"
```

The default build targets your Mac's architecture and uses a local signature without Apple notarization. After rebuilding or moving the app, macOS may ask for Accessibility permission again. No third-party libraries or API keys are required.

## Privacy and limitations

- Dive Longer reads Skydive menu state, focus and the current draft through Accessibility. Once the draft is stable, it sends Return once to the Skydive process. It never retries automatically. Review instructions carefully before authorizing external actions.
- Dive Longer does not record audio, save drafts, read the clipboard or make network requests. Your input method handles dictation and Skydive handles tasks under their respective terms.
- Dive Longer does not turn on continuous Skydive voice listening. Typing can also count toward usage. Savings vary with your workflow. See [OpenAI’s rate card](https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-and-business).
- The integration relies on English Accessibility labels exposed by Skydive. Changes in Skydive's interface or language may affect detection. After clearing a draft, wait for Skydive to become idle before double tapping. Check focus before dictating.
- Dictation has a 60-second limit. After a long press times out, release the button before continuing. If a disconnect lost the release event, the first press and release after reconnecting will only reset the button. If a release event is lost, pause shortcuts from the menu bar to release Fn. Quit the menu bar app to disable Dive Longer.

This independent community project is unaffiliated with OpenAI, Xiaomi, SayAll or Doubao. The MIT license applies to the code and original assets in this repository.
