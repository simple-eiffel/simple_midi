# simple_midi

Standard MIDI Files for Eiffel. Read one, look at its tracks, events and notes, turn ticks
into seconds, build or change one, and write it back. Pure Eiffel, so it behaves the same on
Windows, Linux and macOS.

## Quick start

```eiffel
local
	midi: SIMPLE_MIDI
do
	create midi.make
	midi.read_file ("groove.mid")
	if attached midi.last_file as f then
		across f.notes as n loop
			print (midi.percussion.name (n.key) + " at " + f.seconds_at (n.start_tick).out + " s%N")
		end
	else
		print (midi.last_error)
	end
end
```

## Classes

| Class | What it is |
|---|---|
| `SIMPLE_MIDI` | The front door: `read_file`, `read_bytes`, `write_file`, `bytes_of`, `new_file`, `percussion` |
| `MIDI_FILE` | Format (0, 1, 2), time base (ticks per quarter, or SMPTE), tracks; `notes`, `time_signatures`, `tempo_map`, `seconds_at`, `duration` |
| `MIDI_TRACK` | Events in tick order; `name`, `extend`, `close` |
| `MIDI_EVENT` | A channel message, meta event or system-exclusive message at an absolute tick; queries for notes, tempo, time signature, text |
| `MIDI_NOTE` | A note on paired with its note off: track, channel, key, velocity, start and end ticks |
| `MIDI_TEMPO_MAP` | Ticks to seconds and seconds to ticks; the tempos and where they start |
| `MIDI_PERCUSSION` | General MIDI drum names for keys 35 to 81, and constants such as `Acoustic_snare` |
| `MIDI_READER`, `MIDI_WRITER` | The byte-level work behind `SIMPLE_MIDI` |

## What it handles

- Formats 0, 1 and 2; ticks per quarter note or SMPTE frames (24, 25, 29.97, 30).
- Running status, including after one-byte messages; meta and system-exclusive events cancel it.
- Unknown chunks are skipped; RIFF RMID (`.rmi`) files open like plain ones.
- A track missing its end-of-track event is closed at its last tick.
- A broken file (cut short, a bad header, a data byte with no status, a number over four
  bytes, missing tracks) gives a reason in `last_error` and no file.

## Tests

```
ec.sh run -config simple_midi.ecf -target simple_midi_tests
```

Run from the library folder. The fixtures in `testing/fixtures` are built byte by byte by
`make_fixtures.py` from the specification. The test program also takes
`--dump <file>...` to print each file's notes, which is how it was checked against mido
over the 1,150 files of the Groove MIDI Dataset (all the same, note for note).

## Dependencies

- EiffelBase
- simple_file

## License

MIT
