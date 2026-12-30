#!/bin/bash
# Зліпити персонажів заново: sculpt/make.sh [id...]   (потрібні node і Godot у змінній GODOT)
cd "$(dirname "$0")"; G=${GODOT:-$HOME/Popil/engine/Godot_v4.8-stable_linux.x86_64}; T=$(mktemp -d)
node sculpt.js cast > ../game/scripts/cast.gd || exit 1
IDS=${*:-$(node -e 'console.log(Object.keys(require("./chars.js")).join(" "))')}
echo $IDS | tr ' ' '\n' | xargs -P 6 -n 1 node sculpt.js "$T"
echo $IDS | tr ' ' '\n' | xargs -P 6 -n 5 "$G" --headless --path ../game -s "$PWD/pack.gd" -- "$T" | grep -i error
rm -r "$T"
