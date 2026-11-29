note
	description: "[
		A Standard MIDI File in memory: its format (0 one track, 1 tracks played together,
		2 separate patterns), its time base (ticks per quarter note, or SMPTE frames and
		ticks per frame) and its tracks. Times in seconds come from the tempo map; notes
		are the note-on and note-off pairs.
	]"
	author: "Larry Rix"

class
	MIDI_FILE

inherit
	ITERABLE [MIDI_TRACK]

create
	make, make_smpte

feature {NONE} -- Initialization

	make (a_format, a_ticks_per_quarter: INTEGER)
			-- An empty file of format `a_format' timed in ticks per quarter note.
		require
			known_format: a_format >= 0 and a_format <= 2
			ticks_fit_fifteen_bits: a_ticks_per_quarter >= 1 and a_ticks_per_quarter <= 0x7FFF
		do
			format := a_format
			ticks_per_quarter := a_ticks_per_quarter
			create items.make (4)
		ensure
			format_set: format = a_format
			ticks_set: ticks_per_quarter = a_ticks_per_quarter
			metrical: not is_smpte
			empty: count = 0
		end

	make_smpte (a_format, a_frames_per_second, a_ticks_per_frame: INTEGER)
			-- An empty file of format `a_format' timed in SMPTE frames (24, 25, 29 for
			-- 29.97 drop frame, or 30 a second) of `a_ticks_per_frame' ticks.
		require
			known_format: a_format >= 0 and a_format <= 2
			smpte_rate: a_frames_per_second = 24 or a_frames_per_second = 25 or a_frames_per_second = 29 or a_frames_per_second = 30
			ticks_fit_a_byte: a_ticks_per_frame >= 1 and a_ticks_per_frame <= 255
		do
			format := a_format
			frames_per_second := a_frames_per_second
			ticks_per_frame := a_ticks_per_frame
			create items.make (4)
		ensure
			format_set: format = a_format
			smpte: is_smpte
			rate_set: frames_per_second = a_frames_per_second
			ticks_set: ticks_per_frame = a_ticks_per_frame
			empty: count = 0
		end

feature -- Access

	format: INTEGER
			-- 0: one track; 1: tracks played together; 2: independent patterns.

	ticks_per_quarter: INTEGER
			-- Ticks in a quarter note, 0 for an SMPTE file.

	frames_per_second: INTEGER
			-- An SMPTE file's frame rate (29 stands for 29.97), 0 otherwise.

	ticks_per_frame: INTEGER
			-- An SMPTE file's ticks in a frame, 0 otherwise.

	count: INTEGER
			-- How many tracks.
		do
			Result := items.count
		end

	track alias "[]" (i: INTEGER): MIDI_TRACK
			-- The `i'-th track.
		require
			valid_index: i >= 1 and i <= count
		do
			Result := items [i]
		end

	new_cursor: INDEXABLE_ITERATION_CURSOR [MIDI_TRACK]
			-- The tracks in order.
		do
			Result := items.new_cursor
		end

	last_tick: INTEGER_64
			-- The latest tick of any track.
		do
			across items as ic loop
				Result := Result.max (ic.last_tick)
			end
		ensure
			not_negative: Result >= 0
		end

	tempo_map: MIDI_TEMPO_MAP
			-- Ticks to seconds and back, from the tempo events of every track. Kept
			-- until a track gains an event (tracks only grow), so asking for the
			-- seconds of every note costs one map.
		do
			if attached kept_map as al_map and then kept_event_count = event_count then
				Result := al_map
			else
				create Result.make (Current)
				kept_map := Result
				kept_event_count := event_count
			end
		end

	event_count: INTEGER
			-- How many events in all the tracks.
		do
			across items as ic loop
				Result := Result + ic.count
			end
		ensure
			not_negative: Result >= 0
		end

	seconds_at (a_tick: INTEGER_64): REAL_64
			-- The time of `a_tick', in seconds.
		require
			tick_not_negative: a_tick >= 0
		do
			Result := tempo_map.seconds_at (a_tick)
		end

	duration: REAL_64
			-- The time of the last tick, in seconds.
		do
			Result := seconds_at (last_tick)
		end

	notes: ARRAYED_LIST [MIDI_NOTE]
			-- Every note of every track, ordered by start tick (then track, then order
			-- in the track). A note off ends the oldest open note of its key and
			-- channel; a note still open at its track's end ends there.
		local
			l_open: HASH_TABLE [ARRAYED_LIST [MIDI_NOTE], INTEGER]
			l_slot: INTEGER
			l_note: MIDI_NOTE
			t: INTEGER
		do
			create Result.make (256)
			from t := 1 until t > count loop
				create l_open.make (32)
				across items [t] as ic loop
					if ic.is_note_on or ic.is_note_off then
						l_slot := ic.channel * 128 + ic.key
						if ic.is_note_on then
							create l_note.make (t, ic.channel, ic.key, ic.velocity, ic.tick, Result.count + 1)
							Result.extend (l_note)
							if attached l_open [l_slot] as al_queue then
								al_queue.extend (l_note)
							else
								l_open.force (create {ARRAYED_LIST [MIDI_NOTE]}.make_from_array (<<l_note>>), l_slot)
							end
						elseif attached l_open [l_slot] as al_queue and then not al_queue.is_empty then
							al_queue.first.set_end_tick (ic.tick)
							al_queue.start
							al_queue.remove
						end
					end
				end
				across l_open as ic loop
					across ic as ic_note loop
						ic_note.set_end_tick (items [t].last_tick)
					end
				end
				t := t + 1
			end
			(create {MIDI_MERGE_SORT [MIDI_NOTE]}).sort (Result, agent note_before)
		ensure
			in_order: across 2 |..| Result.count as ic all not note_before (Result [ic], Result [ic - 1]) end
		end

	time_signatures: ARRAYED_LIST [MIDI_EVENT]
			-- Every time-signature event of every track, by tick.
		do
			create Result.make (4)
			across items as ic loop
				across ic as ic_event loop
					if ic_event.is_time_signature then
						Result.extend (ic_event)
					end
				end
			end
			(create {MIDI_MERGE_SORT [MIDI_EVENT]}).sort (Result, agent (a, b: MIDI_EVENT): BOOLEAN do Result := a.tick < b.tick end)
		end

feature -- Status report

	is_smpte: BOOLEAN
			-- Is time counted in SMPTE frames instead of quarter notes?
		do
			Result := frames_per_second > 0
		end

	same_file (other: MIDI_FILE): BOOLEAN
			-- Do both files have the same format, time base and tracks?
		do
			Result := format = other.format and ticks_per_quarter = other.ticks_per_quarter
				and frames_per_second = other.frames_per_second and ticks_per_frame = other.ticks_per_frame
				and count = other.count
			if Result then
				Result := across 1 |..| count as ic all items [ic].same_track (other [ic]) end
			end
		end

feature -- Element change

	extend (a_track: MIDI_TRACK)
			-- Add `a_track' at the end.
		require
			format_0_has_one_track: format = 0 implies count = 0
			not_already_here: across Current as ic all ic /= a_track end
		do
			items.extend (a_track)
		ensure
			one_more: count = old count + 1
			added_last: track (count) = a_track
		end

feature {NONE} -- Implementation

	items: ARRAYED_LIST [MIDI_TRACK]
			-- The tracks.

	kept_map: detachable MIDI_TEMPO_MAP
			-- The tempo map last built.

	kept_event_count: INTEGER
			-- `event_count' when `kept_map' was built.

	note_before (a, b: MIDI_NOTE): BOOLEAN
			-- Does `a' come before `b': earlier start, then earlier in the reading order?
		do
			Result := a.start_tick < b.start_tick or else (a.start_tick = b.start_tick and a.serial < b.serial)
		end

invariant
	one_time_base: is_smpte = (ticks_per_quarter = 0)
	smpte_has_ticks: is_smpte implies ticks_per_frame >= 1
	format_0_one_track: format = 0 implies count <= 1

end
