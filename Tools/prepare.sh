#!/bin/bash
set -euo pipefail
swift Tools/Icon.swift
tmp=$(mktemp -d)
trap 'rm -f "$tmp/call.wav" "$tmp/prompt.wav"; rmdir "$tmp"' EXIT
espeak-ng -v en-us+m3 -s 177 -a 165 -p 69 -g 3 -w "$tmp/call.wav" "Hey! You didn't finish! Get down and finish your push-ups! You didn't finish!"
python3 - "$tmp" <<'PY'
import wave, sys, array, math
with wave.open(sys.argv[1]+"/call.wav","rb") as source:
    assert source.getsampwidth()==2 and source.getnchannels()==1
    samples=array.array("h",source.readframes(source.getnframes()))
    rate=source.getframerate()
    # A short slapback and soft limiting give the coach a megaphone sound.
    lag=int(rate*0.076)
    def clip(x):
        return int(30400*math.tanh(x/11200))
    output=array.array("h",(clip(v+(samples[i-lag]*0.24 if i>=lag else 0)) for i,v in enumerate(samples)))
    assert 2*rate < len(output) < 25*rate and max(output)>22000
    with wave.open(sys.argv[1]+"/prompt.wav","wb") as dest:
        dest.setparams(source.getparams())
        dest.writeframes(output.tobytes())
PY
afconvert -f caff -d LEI16 "$tmp/prompt.wav" App/Coach.caf
afinfo App/Coach.caf
xcodegen generate
