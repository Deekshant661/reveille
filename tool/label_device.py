"""Stamps exercise and true rep count onto recordings pulled off a phone.

    python -P tool/label_device.py <file> <exercise> <trueReps>

Recordings are written with whatever exercise the app had configured, and the
true count only the person who did the set knows. Both have to be set before
`dart run tool/replay.dart test/corpus/device` means anything.
"""
import json
import sys

path, exercise, truth = sys.argv[1], sys.argv[2], int(sys.argv[3])
d = json.load(open(path, encoding='utf-8'))
d['exercise'] = exercise
d['truthReps'] = truth
json.dump(d, open(path, 'w', encoding='utf-8'))
print(f"{path}: {exercise}, {truth} reps, {len(d['samples'])} samples")
