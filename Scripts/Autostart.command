#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="$HOME/Applications/Lichtwahl.app"
label=de.lokal.Lichtwahl.Mount
domain="gui/$(id -u)"
agent="$HOME/Library/LaunchAgents/$label.plist"
if [[ "${1:-}" = off ]]; then
    launchctl bootout "$domain/$label" 2>/dev/null || true
    if [[ -f "$agent" ]]; then mv "$agent" "$agent.disabled"; fi
    echo "Autostart deaktiviert."
    exit 0
fi
codesign --verify ../build/Build/Products/Release/Lichtwahl.app
if [[ -e "$app" && "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" != de.lokal.Lichtwahl ]]; then exit 1; fi
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
launchctl bootout "$domain/$label" 2>/dev/null || true
ditto --noextattr ../build/Build/Products/Release/Lichtwahl.app "$app"
codesign --verify "$app"
plutil -create xml1 "$agent"
plutil -insert Label -string "$label" "$agent"
plutil -insert ProgramArguments -xml '<array/>' "$agent"
plutil -insert ProgramArguments.0 -string "$app/Contents/MacOS/LichtwahlMount" "$agent"
plutil -insert ProcessType -string Background "$agent"
plutil -insert RunAtLoad -bool true "$agent"
plutil -insert LimitLoadToSessionType -string Aqua "$agent"
launchctl bootstrap "$domain" "$agent"
sleep 2
launchctl print "$domain/$label" | grep -E 'state =|pid =|last exit code'
