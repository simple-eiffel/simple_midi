# Changelog

All notable changes to simple_midi.

## 0.1.0 - 2026-11-29

First release.

### Added
- **Read Standard MIDI Files** (`MIDI_READER`, `SIMPLE_MIDI.read_file`): formats 0, 1 and 2;
  ticks per quarter note or SMPTE frames; running status (canceled by meta and
  system-exclusive events, as the specification says); unknown chunks skipped; RIFF RMID
  files. A track without its end-of-track event is closed at its last tick. A broken file
  gives a reason in `last_error`, never a crash.
- **Write them** (`MIDI_WRITER`): every event with its own status byte; tracks are closed.
- **Ticks to seconds and back** (`MIDI_TEMPO_MAP`): 120 BPM until the first tempo event,
  tempo events from every track, SMPTE time (29 frames stands for 29.97).
- **Notes** (`MIDI_FILE.notes`): each note on paired with the note off that ends it (the
  oldest open note of the key and channel ends first; a note still open ends with its track).
- **General MIDI drum names** (`MIDI_PERCUSSION`): keys 35 to 81.

### Checked
- 11 tests on Windows and Linux, on files built byte by byte from the specification.
- The Groove MIDI Dataset (1,150 files from real drummers, 446,312 notes) read note for note
  the same as mido 1.3: ticks, ends, channel, key, velocity, and seconds within 2
  microseconds.
