note
	description: "[
		Writes a Standard MIDI File. Every event carries its own status byte (no running
		status), which every reader accepts; a track without an end-of-track event gets
		one at its last tick.
	]"
	author: "Larry Rix"

class
	MIDI_WRITER

create
	make

feature {NONE} -- Initialization

	make
			-- A writer.
		do
			last_error := ""
			create out_bytes.make (0)
		end

feature -- Access

	last_error: STRING_32
			-- Why the last write failed, empty when it succeeded.

	bytes_of (a_file: MIDI_FILE): ARRAY [NATURAL_8]
			-- `a_file' as the bytes of a Standard MIDI File, indexed from 1.
		local
			l_length_at, l_track_start, i: INTEGER
			l_previous: INTEGER_64
			l_track: MIDI_TRACK
		do
			create out_bytes.make (1024)
			put_tag ("MThd")
			put_32 (6)
			put_16 (a_file.format)
			put_16 (a_file.count)
			if a_file.is_smpte then
				put_byte (256 - a_file.frames_per_second)
				put_byte (a_file.ticks_per_frame)
			else
				put_16 (a_file.ticks_per_quarter)
			end
			across a_file as ic loop
				l_track := ic
				put_tag ("MTrk")
				l_length_at := out_bytes.count + 1
				put_32 (0)
				l_track_start := out_bytes.count
				l_previous := 0
				from i := 1 until i > l_track.count loop
					put_event (l_track [i], l_track [i].tick - l_previous)
					l_previous := l_track [i].tick
					i := i + 1
				end
				if not l_track.is_ended then
					put_variable (l_track.last_tick - l_previous)
					put_byte (0xFF)
					put_byte (0x2F)
					put_byte (0)
				end
				set_32 (l_length_at, out_bytes.count - l_track_start)
			end
			create Result.make_filled (0, 1, out_bytes.count)
			from i := 1 until i > out_bytes.count loop
				Result [i] := out_bytes [i]
				i := i + 1
			end
			create out_bytes.make (0)
		ensure
			from_one: Result.lower = 1
			has_header_and_tracks: Result.count >= 14 + 8 * a_file.count
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did the last write fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	write_file (a_file: MIDI_FILE; a_path: READABLE_STRING_GENERAL)
			-- Write `a_file' to `a_path' (replacing what is there).
		require
			path_not_empty: not a_path.is_empty
		local
			l_out: SIMPLE_FILE
		do
			last_error := ""
			create l_out.make (a_path)
			if not l_out.write_bytes (bytes_of (a_file)) then
				last_error := {STRING_32} "Could not write " + a_path.as_string_32
				if l_out.has_error then
					last_error.append ({STRING_32} ": " + l_out.last_error)
				end
			end
		end

feature {NONE} -- Implementation

	out_bytes: ARRAYED_LIST [NATURAL_8]
			-- The bytes being written.

	put_event (a_event: MIDI_EVENT; a_delta: INTEGER_64)
			-- Write `a_event' after `a_delta' ticks.
		require
			delta_not_negative: a_delta >= 0
		do
			put_variable (a_delta)
			put_byte (a_event.status)
			if a_event.is_channel_message then
				put_byte (a_event.data_1)
				if a_event.kind /= 0xC and a_event.kind /= 0xD then
					put_byte (a_event.data_2)
				end
			else
				if a_event.is_meta then
					put_byte (a_event.meta_type)
				end
				put_variable (a_event.data.count)
				across a_event.data as ic loop
					out_bytes.extend (ic)
				end
			end
		end

	put_variable (a_value: INTEGER_64)
			-- Write `a_value' as a variable-length number.
		require
			fits_28_bits: a_value >= 0 and a_value <= 0x0FFFFFFF
		local
			l_groups: ARRAYED_LIST [INTEGER]
			l_rest: INTEGER_64
			i: INTEGER
		do
			create l_groups.make (4)
			from l_rest := a_value until l_rest < 128 loop
				l_groups.put_front ((l_rest \\ 128).to_integer_32)
				l_rest := l_rest // 128
			end
			l_groups.put_front (l_rest.to_integer_32)
			from i := 1 until i > l_groups.count loop
				if i < l_groups.count then
					put_byte (l_groups [i] + 128)
				else
					put_byte (l_groups [i])
				end
				i := i + 1
			end
		end

	put_byte (a_byte: INTEGER)
			-- Write one byte.
		require
			a_byte: a_byte >= 0 and a_byte <= 255
		do
			out_bytes.extend (a_byte.to_natural_8)
		end

	put_16 (a_value: INTEGER)
			-- Write two bytes, most significant first.
		do
			put_byte ((a_value // 256) \\ 256)
			put_byte (a_value \\ 256)
		end

	put_32 (a_value: INTEGER)
			-- Write four bytes, most significant first.
		do
			put_16 ((a_value // 65536) \\ 65536)
			put_16 (a_value \\ 65536)
		end

	set_32 (i, a_value: INTEGER)
			-- Overwrite the four bytes from `i' with `a_value'.
		do
			out_bytes [i] := ((a_value // 16777216) \\ 256).to_natural_8
			out_bytes [i + 1] := ((a_value // 65536) \\ 256).to_natural_8
			out_bytes [i + 2] := ((a_value // 256) \\ 256).to_natural_8
			out_bytes [i + 3] := (a_value \\ 256).to_natural_8
		end

	put_tag (a_tag: STRING_8)
			-- Write a four-letter chunk tag.
		require
			four_letters: a_tag.count = 4
		do
			across a_tag as ic loop
				put_byte (ic.code)
			end
		end

end
