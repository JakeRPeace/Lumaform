# Lumaform

Lumaform is a live wallpaper studio for Apple silicon Macs running macOS 26 or later. Describe a scene, choose a palette, and watch the result move on your desktop. Apple Intelligence directs the composition on device, and Metal renders it in real time.

![Spirit Grove, a moonlit forest reflected in a pool beyond mossy steps](Preview/Spirit-Grove.png)

## Get started

Download **Lumaform.zip** from the [latest release](https://github.com/JakeRPeace/Lumaform/releases/latest), unzip it, and move Lumaform to Applications. The local build is ad hoc signed and has no Apple notarization. You can also build it from source.

1. Open the editor and select **Horizon**, **Vortex**, **Silk**, **Prism**, **Orbit**, or **Spirit Grove**. You can also write a prompt and press **⌘Return**. Generation needs Apple Intelligence enabled and ready. The scene presets, color controls and effects work independently.
2. Choose **Cyberpunk**, **Solarpunk**, **Grunge**, **Fire**, **Glacier**, or **Vaporwave**. Click the color swatches to customize individual colors. Use **Effects** to add ambient motion or change the geometry.
3. Select a display and click **Set Wallpaper**. Further edits affect only the preview until you apply them. Use the heart to save a favorite, or **⌘S** to export a full-resolution PNG.
4. Close the editor or press **⌘H** to leave the wallpaper playing. Click the waveform in the menu bar to open the editor, pause playback, or stop the wallpaper.

## Login and updates

Turn on **Launch at Login** in the menu bar or editor settings. With that option on, cold starts go straight to the menu bar and resume the last applied wallpaper. Reopening the running app brings back the editor. **Stop Wallpaper** clears the applied scene. **Quit** restores the macOS desktop until the next launch.

The installed copy in Applications can check for stable releases at startup and every six hours. Enable **Install updates automatically** in settings. This private repository requires an authenticated GitHub CLI at `/opt/homebrew/bin/gh` or `/usr/local/bin/gh`. A check uses the GitHub release API. The app checks the publisher, archive digest, bundle identity, version and code signature before installing. Close the editor to allow a staged update to install.

The app stores its library and preferences locally. Prompts, wallpaper data and exported images stay on your Mac.

## Build and test

Install Apple's Command Line Tools with the macOS 26 SDK. No package downloads are required.

```sh
./build.sh
./check.sh
```

The default build writes `../Lumaform.app`. To choose a different destination for one build, pass a path ending in `.app`. Runtime shader compilation uses the system Metal framework. The playback check uses temporary windows in an unlocked desktop session and tests Hide, Unhide, closing the editor, stopping playback and motion in all 36 preset combinations.

Run `./build.sh --install` to also refresh the copy in Applications and relaunch it. The build creates a local, ignored `.install-locally` marker so subsequent plain `./build.sh` runs update this Mac too. Remove the marker to return to build-only mode. The Applications folder must be writable by the current user.

## Publish a release

Increment both version fields in `Info.plist`. Commit the change, push it to GitHub and run the checks above. Package the signed app as `Lumaform.zip` and use the matching numeric tag. The updater accepts stable releases and uploads by the repository owner.

```sh
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
ditto -c -k --keepParent --norsrc ../Lumaform.app Lumaform.zip
gh release create "v$version" Lumaform.zip --target "$(git rev-parse HEAD)" --generate-notes
```
