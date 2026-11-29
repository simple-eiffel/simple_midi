note
	description: "[
		Ticks to seconds and back for one MIDI file. A metrical file starts at 120 beats a
		minute (500,000 microseconds a quarter) until its first tempo event; tempo events
		from every track count (format 1 keeps them in the first track), and of several at
		one tick the last one read wins. An SMPTE file has no tempo: a tick is a fixed
		fraction of a frame (29 frames stands for 29.97).
	]"
	author: "Larry Rix"

class
	MIDI_TEMPO_MAP

create
	make

feature {NONE} -- Initialization

	make (a_file: MIDI_FILE)
			-- The tempo map of `a_file'.
		local
			l_events: ARRAYED_LIST [MIDI_EVENT]
			l_seconds: REAL_64
			i: INTEGER
		do
			ticks_per_quarter := a_file.ticks_per_quarter
			if a_file.is_smpte then
				if a_file.frames_per_second = 29 then
					seconds_per_tick := 1.0 / (29.97 * a_file.ticks_per_frame)
				else
					seconds_per_tick := 1.0 / (a_file.frames_per_second * a_file.ticks_per_frame)
				end
			end
			create change_ticks.make (8)
			create change_tempos.make (8)
			create change_seconds.make (8)
			change_ticks.extend (0)
			change_tempos.extend (Default_tempo)
			change_seconds.extend (0.0)
			if not a_file.is_smpte then
				create l_events.make (8)
				across a_file as ic loop
					across ic as ic_event loop
						if ic_event.is_tempo and then ic_event.microseconds_per_quarter > 0 then
							l_events.extend (ic_event)
						end
					end
				end
				(create {MIDI_MERGE_SORT [MIDI_EVENT]}).sort (l_events, agent (a, b: MIDI_EVENT): BOOLEAN do Result := a.tick < b.tick end)
				from i := 1 until i > l_events.count loop
					if l_events [i].tick = change_ticks.last then
						change_tempos [change_tempos.count] := l_events [i].microseconds_per_quarter
					else
						l_seconds := change_seconds.last + span_seconds (l_events [i].tick - change_ticks.last, change_tempos.last)
						change_ticks.extend (l_events [i].tick)
						change_tempos.extend (l_events [i].microseconds_per_quarter)
						change_seconds.extend (l_seconds)
					end
					i := i + 1
				end
			end
		ensure
			starts_at_zero: change_ticks.first = 0 and change_seconds.first = 0.0
		end

feature -- Access

	seconds_at (a_tick: INTEGER_64): REAL_64
			-- The time of `a_tick', in seconds from the start.
		require
			tick_not_negative: a_tick >= 0
		local
			i: INTEGER
		do
			if seconds_per_tick > 0.0 then
				Result := a_tick * seconds_per_tick
			else
				i := change_at_tick (a_tick)
				Result := change_seconds [i] + span_seconds (a_tick - change_ticks [i], change_tempos [i])
			end
		ensure
			not_negative: Result >= 0.0
		end

	tick_at (a_seconds: REAL_64): REAL_64
			-- The tick (with its fraction) at `a_seconds' from the start.
		require
			seconds_not_negative: a_seconds >= 0.0
		local
			i, l_low, l_high, l_mid: INTEGER
		do
			if seconds_per_tick > 0.0 then
				Result := a_seconds / seconds_per_tick
			else
				from
					l_low := 1
					l_high := change_seconds.count
				until
					l_low >= l_high
				loop
					l_mid := (l_low + l_high + 1) // 2
					if change_seconds [l_mid] <= a_seconds then
						l_low := l_mid
					else
						l_high := l_mid - 1
					end
				end
				i := l_low
				Result := change_ticks [i] + (a_seconds - change_seconds [i]) * 1.0e6 * ticks_per_quarter / change_tempos [i]
			end
		ensure
			not_negative: Result >= 0.0
		end

	microseconds_per_quarter_at (a_tick: INTEGER_64): INTEGER
			-- The tempo in force at `a_tick'.
		require
			metrical: not is_smpte
			tick_not_negative: a_tick >= 0
		do
			Result := change_tempos [change_at_tick (a_tick)]
		ensure
			positive: Result > 0
		end

	beats_per_minute_at (a_tick: INTEGER_64): REAL_64
			-- The tempo in force at `a_tick', in quarter notes a minute.
		require
			metrical: not is_smpte
			tick_not_negative: a_tick >= 0
		do
			Result := 60.0e6 / microseconds_per_quarter_at (a_tick)
		end

	change_count: INTEGER
			-- How many tempos, counting the one in force at tick 0.
		do
			Result := change_ticks.count
		end

	change_tick (i: INTEGER): INTEGER_64
			-- Where the `i'-th tempo starts.
		require
			valid_index: i >= 1 and i <= change_count
		do
			Result := change_ticks [i]
		end

	change_tempo (i: INTEGER): INTEGER
			-- The `i'-th tempo, in microseconds a quarter note.
		require
			valid_index: i >= 1 and i <= change_count
		do
			Result := change_tempos [i]
		end

feature -- Status report

	is_smpte: BOOLEAN
			-- Is time fixed by SMPTE frames?
		do
			Result := seconds_per_tick > 0.0
		end

feature -- Constants

	Default_tempo: INTEGER = 500_000
			-- 120 quarter notes a minute, the tempo before any tempo event.

feature {NONE} -- Implementation

	ticks_per_quarter: INTEGER
			-- The file's ticks in a quarter note (0 for SMPTE).

	seconds_per_tick: REAL_64
			-- An SMPTE file's fixed tick length, 0 for a metrical file.

	change_ticks: ARRAYED_LIST [INTEGER_64]
			-- Where each tempo starts.

	change_tempos: ARRAYED_LIST [INTEGER]
			-- Each tempo, in microseconds a quarter note.

	change_seconds: ARRAYED_LIST [REAL_64]
			-- When each tempo starts, in seconds.

	span_seconds (a_ticks: INTEGER_64; a_tempo: INTEGER): REAL_64
			-- How long `a_ticks' last at `a_tempo'.
		require
			metrical: ticks_per_quarter > 0
		do
			Result := a_ticks * (a_tempo / 1.0e6) / ticks_per_quarter
		end

	change_at_tick (a_tick: INTEGER_64): INTEGER
			-- The last tempo starting at or before `a_tick'.
		local
			l_low, l_high, l_mid: INTEGER
		do
			from
				l_low := 1
				l_high := change_ticks.count
			until
				l_low >= l_high
			loop
				l_mid := (l_low + l_high + 1) // 2
				if change_ticks [l_mid] <= a_tick then
					l_low := l_mid
				else
					l_high := l_mid - 1
				end
			end
			Result := l_low
		ensure
			valid: Result >= 1 and Result <= change_ticks.count
			starts_before: change_ticks [Result] <= a_tick
		end

invariant
	parallel_lists: change_ticks.count = change_tempos.count and change_tempos.count = change_seconds.count
	one_tempo_at_least: change_ticks.count >= 1
	smpte_or_metrical: (seconds_per_tick > 0.0) = (ticks_per_quarter = 0)

end
