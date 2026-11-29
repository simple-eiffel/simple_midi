note
	description: "[
		Tests for simple_midi. The files in testing/fixtures are built byte by byte by
		make_fixtures.py from the Standard MIDI File specification (run from the library
		folder), so every number expected here is worked out from the specification, not
		taken from another reader.
	]"
	author: "Larry Rix"

class
	LIB_TESTS

inherit
	TEST_SET_BASE

feature -- Fixtures

	fixture (a_name: STRING): STRING_32
			-- The path of fixture `a_name'.
		do
			Result := (create {EXECUTION_ENVIRONMENT}).current_working_path.extended ("testing").extended ("fixtures").extended (a_name).name
		end

	read_fixture (a_name: STRING): MIDI_FILE
			-- Fixture `a_name', read; the test fails if it does not read.
		local
			l_midi: SIMPLE_MIDI
		do
			create l_midi.make
			l_midi.read_file (fixture (a_name))
			assert (a_name + " reads: " + l_midi.last_error.to_string_8, not l_midi.has_error)
			check attached l_midi.last_file as al_file then
				Result := al_file
			end
		end

	close_to (a, b: REAL_64): BOOLEAN
			-- Within a microsecond?
		do
			Result := (a - b).abs < 1.0e-6
		end

feature -- Tests

	test_format_0_groove
			-- Two bars, 480 ticks a quarter: 24 notes, kicks on 1 and 3, running status
			-- after the first note, offs as velocity 0 and as real note offs.
		local
			f: MIDI_FILE
			l_notes: ARRAYED_LIST [MIDI_NOTE]
			l_kicks: ARRAYED_LIST [INTEGER_64]
		do
			f := read_fixture ("groove_format0.mid")
			assert ("format 0", f.format = 0)
			assert ("480 ticks", f.ticks_per_quarter = 480 and not f.is_smpte)
			assert ("one track", f.count = 1)
			assert ("named: " + f [1].name, f [1].name.same_string ("Groove"))
			assert ("ended", f [1].is_ended)
			assert ("last tick 3840: " + f.last_tick.out, f.last_tick = 3840)
			l_notes := f.notes
			assert ("24 notes: " + l_notes.count.out, l_notes.count = 24)
			create l_kicks.make (4)
			across l_notes as ic loop
				assert ("on the drum channel", ic.channel = 9)
				assert ("120 ticks long", ic.end_tick - ic.start_tick = 120)
				if ic.key = {MIDI_PERCUSSION}.Bass_drum_1 then
					l_kicks.extend (ic.start_tick)
					assert ("kick velocity 100", ic.velocity = 100)
				end
			end
			assert ("kicks on 1 and 3", l_kicks.count = 4 and then (l_kicks [1] = 0 and l_kicks [2] = 960 and l_kicks [3] = 1920 and l_kicks [4] = 2880))
			assert ("same tick: hi-hat read first", l_notes [1].key = 42 and l_notes [2].key = 36)
			assert ("one time signature", f.time_signatures.count = 1)
			assert ("4/4", f.time_signatures [1].numerator = 4 and f.time_signatures [1].denominator = 4)
		end

	test_tempo_change
			-- 120 BPM for bar 1, 100 BPM from tick 1920.
		local
			f: MIDI_FILE
			m: MIDI_TEMPO_MAP
		do
			f := read_fixture ("groove_format0.mid")
			m := f.tempo_map
			assert ("two tempos", m.change_count = 2)
			assert ("second at 1920", m.change_tick (2) = 1920 and m.change_tempo (2) = 600_000)
			assert ("tick 960 is 1.0 s: " + m.seconds_at (960).out, close_to (m.seconds_at (960), 1.0))
			assert ("tick 1920 is 2.0 s", close_to (m.seconds_at (1920), 2.0))
			assert ("tick 2880 is 3.2 s: " + m.seconds_at (2880).out, close_to (m.seconds_at (2880), 3.2))
			assert ("4.4 s long: " + f.duration.out, close_to (f.duration, 4.4))
			assert ("3.2 s is tick 2880: " + m.tick_at (3.2).out, (m.tick_at (3.2) - 2880.0).abs < 1.0e-6)
			assert ("0.5 s is tick 480", (m.tick_at (0.5) - 480.0).abs < 1.0e-6)
			assert ("120 then 100 BPM", (m.beats_per_minute_at (100) - 120.0).abs < 1.0e-9 and (m.beats_per_minute_at (2000) - 100.0).abs < 1.0e-9)
		end

	test_format_1_tracks
			-- A tempo track and a drum track, an unknown chunk between them; one-byte
			-- messages with running status; a pitch bend; a sysex.
		local
			f: MIDI_FILE
			t: MIDI_TRACK
			l_notes: ARRAYED_LIST [MIDI_NOTE]
		do
			f := read_fixture ("format1.mid")
			assert ("format 1", f.format = 1 and f.ticks_per_quarter = 96)
			assert ("two tracks, the unknown chunk skipped: " + f.count.out, f.count = 2)
			assert ("names", f [1].name.same_string ("Tempo") and f [2].name.same_string ("Drums"))
			t := f [2]
			assert ("18 events: " + t.count.out, t.count = 18)
			assert ("program change", t [2].is_channel_message and then (t [2].kind = 0xC and t [2].channel = 9 and t [2].data_1 = 0))
			assert ("running status on a one-byte message", t [3].is_channel_message and then (t [3].kind = 0xC and t [3].data_1 = 25))
			assert ("pitch bend", t [4].is_channel_message and then (t [4].kind = 0xE and t [4].channel = 0 and t [4].data_2 = 64))
			assert ("sysex", t [5].is_sysex and t [5].data.count = 5 and t [5].data [5] = 0xF7)
			l_notes := f.notes
			assert ("six crashes", l_notes.count = 6 and across l_notes as ic all ic.key = 49 and ic.velocity = 127 and ic.track = 2 end)
			assert ("tempo from the other track: the sixth is at 2.0 s", close_to (f.seconds_at (l_notes [6].start_tick), 2.0))
			assert ("3/4", f.time_signatures.count = 1 and then f.time_signatures [1].numerator = 3)
		end

	test_smpte
			-- 25 frames a second, 40 ticks a frame: 1000 ticks a second.
		local
			f: MIDI_FILE
		do
			f := read_fixture ("smpte25.mid")
			assert ("SMPTE", f.is_smpte and f.frames_per_second = 25 and f.ticks_per_frame = 40)
			assert ("two notes", f.notes.count = 2)
			assert ("second at 1.5 s", close_to (f.seconds_at (f.notes [2].start_tick), 1.5))
			assert ("1.5 s is tick 1500", (f.tempo_map.tick_at (1.5) - 1500.0).abs < 1.0e-6)
		end

	test_note_pairing
			-- Same key twice before an off: first off ends the first; an open note ends
			-- at the track's end.
		local
			f: MIDI_FILE
			n: ARRAYED_LIST [MIDI_NOTE]
		do
			f := read_fixture ("overlapping.mid")
			n := f.notes
			assert ("three notes", n.count = 3)
			assert ("first 0 to 20", n [1].velocity = 80 and n [1].start_tick = 0 and n [1].end_tick = 20)
			assert ("second 10 to 30", n [2].velocity = 81 and n [2].start_tick = 10 and n [2].end_tick = 30)
			assert ("open hi-hat runs to the end: " + n [3].end_tick.out, n [3].key = 46 and n [3].start_tick = 30 and n [3].end_tick = 130)
		end

	test_missing_end_of_track
			-- A track without its end-of-track event is closed at its last tick.
		local
			f: MIDI_FILE
		do
			f := read_fixture ("no_end_of_track.mid")
			assert ("closed", f [1].is_ended and f [1].count = 3 and f [1].last_tick = 240)
		end

	test_rmid
			-- A RIFF RMID wrapper holds the same file.
		do
			assert ("same as the plain file", read_fixture ("format1.rmi").same_file (read_fixture ("format1.mid")))
		end

	test_bad_files
			-- Broken files give a reason and no file, never a crash.
		do
			expect_error ("bad_cut_short.mid", "past the end of the file")
			expect_error ("bad_not_midi.mid", "not a MIDI file")
			expect_error ("bad_no_status.mid", "no status")
			expect_error ("bad_long_number.mid", "longer than 4 bytes")
			expect_error ("bad_missing_track.mid", "promises 3 tracks")
			expect_error ("no_such_file.mid", "No file")
		end

	test_round_trip
			-- Every good fixture, written and read back, is the same file.
		local
			l_midi: SIMPLE_MIDI
			f: MIDI_FILE
		do
			create l_midi.make
			across <<"groove_format0.mid", "format1.mid", "smpte25.mid", "no_end_of_track.mid", "overlapping.mid", "format1.rmi">> as ic loop
				f := read_fixture (ic)
				l_midi.read_bytes (l_midi.bytes_of (f))
				assert (ic + " reads back: " + l_midi.last_error.to_string_8, not l_midi.has_error)
				assert (ic + " is the same", attached l_midi.last_file as al_back and then al_back.same_file (f))
			end
		end

	test_build_and_write
			-- A file built in code: delta times at the edges of 1, 2, 3 and 4 bytes, a
			-- written file on disk, read back.
		local
			l_midi: SIMPLE_MIDI
			f: MIDI_FILE
			t: MIDI_TRACK
			l_ticks: ARRAY [INTEGER_64]
			l_path: STRING_32
			l_bytes: ARRAY [NATURAL_8]
			i: INTEGER
		do
			create l_midi.make
			f := l_midi.new_file (0, 960)
			create t.make
				-- Deltas 0, 127, 128, 16383, 16384, 2097151, 2097152, 268435455: the last of
				-- each length and the first of the next
			l_ticks := {ARRAY [INTEGER_64]} <<0, 127, 255, 16_638, 33_022, 2_130_173, 4_227_325, 272_662_780>>
			across l_ticks as ic loop
				t.extend (create {MIDI_EVENT}.make_channel (ic, 0x99, 38, 90))
			end
			f.extend (t)
			l_bytes := l_midi.bytes_of (f)
				-- Header 14, track header 8, eight 3-byte notes with deltas of 1, 1, 2, 2, 3, 3, 4, 4
				-- bytes, the end of track (delta 1 + 3)
			assert ("size: " + l_bytes.count.out, l_bytes.count = 14 + 8 + 8 * 3 + (1 + 1 + 2 + 2 + 3 + 3 + 4 + 4) + 4)
			l_path := fixture ("written_by_test.mid")
			l_midi.write_file (f, l_path)
			assert ("written: " + l_midi.last_error.to_string_8, not l_midi.has_error)
			l_midi.read_file (l_path)
			check attached l_midi.last_file as al_back then
				assert ("the writer ended the track", al_back [1].count = l_ticks.count + 1 and al_back [1].is_ended)
				from i := 1 until i > l_ticks.count loop
					assert ("tick " + i.out, al_back [1] [i].tick = l_ticks [i])
					i := i + 1
				end
			end
			assert ("cleaned up", (create {SIMPLE_FILE}.make (l_path)).delete)
		end

	test_percussion_names
			-- The General MIDI drum map.
		local
			p: MIDI_PERCUSSION
		do
			create p
			assert ("35", p.name (35).same_string ("Acoustic Bass Drum"))
			assert ("42", p.name (42).same_string ("Closed Hi-Hat"))
			assert ("81", p.name (81).same_string ("Open Triangle"))
			assert ("outside", not p.has (34) and p.name (34).same_string ("Key 34"))
			assert ("constants agree", p.name ({MIDI_PERCUSSION}.Ride_cymbal_2).same_string ("Ride Cymbal 2"))
		end

feature {NONE} -- Helpers

	expect_error (a_name, a_reason: STRING)
			-- Fixture `a_name' must fail with a reason containing `a_reason'.
		local
			l_midi: SIMPLE_MIDI
		do
			create l_midi.make
			l_midi.read_file (fixture (a_name))
			assert (a_name + " fails", l_midi.has_error and l_midi.last_file = Void)
			assert (a_name + " says why: " + l_midi.last_error.to_string_8, l_midi.last_error.has_substring (a_reason))
		end

end
