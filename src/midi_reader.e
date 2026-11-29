note
	description: "[
		Reads a Standard MIDI File (formats 0, 1 and 2; ticks per quarter or SMPTE time),
		also inside a RIFF RMID wrapper. Running status is honored; a meta event or a
		system-exclusive message cancels it. Chunks other than MThd and MTrk are skipped.
		A track missing its end-of-track event is closed at its last tick. A file that is
		cut short or breaks the format gives `last_error' and no file.
	]"
	author: "Larry Rix"

class
	MIDI_READER

create
	make

feature {NONE} -- Initialization

	make
			-- A reader with nothing read.
		do
			last_error := ""
			create bytes.make_empty
		ensure
			nothing_read: last_file = Void and not has_error
		end

feature -- Access

	last_file: detachable MIDI_FILE
			-- The file the last read gave, if it succeeded.

	last_error: STRING_32
			-- Why the last read failed, empty when it succeeded.

feature -- Status report

	has_error: BOOLEAN
			-- Did the last read fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	read_file (a_path: READABLE_STRING_GENERAL)
			-- Read the MIDI file at `a_path'.
		require
			path_not_empty: not a_path.is_empty
		local
			l_file: SIMPLE_FILE
		do
			create l_file.make (a_path)
			if not l_file.exists then
				last_file := Void
				last_error := {STRING_32} "No file at " + a_path.as_string_32
			else
				read_bytes (l_file.read_bytes)
				if has_error then
					last_error := a_path.as_string_32 + {STRING_32} ": " + last_error
				end
			end
		ensure
			one_outcome: has_error = (last_file = Void)
		end

	read_bytes (a_bytes: ARRAY [NATURAL_8])
			-- Read a MIDI file held in `a_bytes'.
		local
			l_length: INTEGER
		do
			last_file := Void
			last_error := ""
			bytes := a_bytes
			position := a_bytes.lower
			limit := a_bytes.upper
			if a_bytes.count >= 12 and then tag_at (position, "RIFF") and then tag_at (position + 8, "RMID") then
					-- A RIFF wrapper: the MIDI file is the "data" chunk.
				from position := position + 12 until has_error or else tag_at (position, "data") or else position + 8 > limit loop
					l_length := little_endian_32 (position + 4)
					position := position + 8 + l_length + l_length \\ 2
				end
				if tag_at (position, "data") then
					l_length := little_endian_32 (position + 4)
					position := position + 8
					limit := (position + l_length - 1).min (limit)
				else
					fail ("a RIFF RMID file without a data chunk")
				end
			end
			if not has_error then
				read_file_chunks
			end
			if has_error then
				last_file := Void
			end
			create bytes.make_empty
		ensure
			one_outcome: has_error = (last_file = Void)
		end

feature {NONE} -- Reading

	read_file_chunks
			-- Read the header chunk and then the tracks.
		local
			l_length, l_format, l_tracks, l_division, l_chunk_end, l_found: INTEGER
			l_file: detachable MIDI_FILE
		do
			if not tag_at (position, "MThd") then
				fail ("not a MIDI file (it does not start with MThd)")
			elseif position + 13 > limit then
				fail ("the header is cut short")
			else
				l_length := big_endian_32 (position + 4)
				if l_length < 6 then
					fail ("the header is " + l_length.out + " bytes, under the 6 it needs")
				else
					l_format := big_endian_16 (position + 8)
					l_tracks := big_endian_16 (position + 10)
					l_division := big_endian_16 (position + 12)
					position := position + 8 + l_length
					if l_format > 2 then
						fail ("format " + l_format.out + " is not 0, 1 or 2")
					elseif l_format = 0 and l_tracks /= 1 then
						fail ("a format 0 file has " + l_tracks.out + " tracks, not 1")
					elseif l_division = 0 then
						fail ("the division is 0 ticks")
					elseif l_division >= 0x8000 then
						if smpte_rate (l_division // 256) = 0 or l_division \\ 256 = 0 then
							fail ("SMPTE division " + l_division.to_hex_string + " is not 24, 25, 29 or 30 frames with at least one tick")
						else
							create l_file.make_smpte (l_format, smpte_rate (l_division // 256), l_division \\ 256)
						end
					else
						create l_file.make (l_format, l_division)
					end
				end
			end
			if attached l_file as al_file then
				from until has_error or l_found = l_tracks or position + 7 > limit loop
					l_length := big_endian_32 (position + 4)
					l_chunk_end := position + 8 + l_length - 1
					if l_length < 0 or l_chunk_end > limit then
						fail ("track " + (l_found + 1).out + " says it is " + l_length.out + " bytes, past the end of the file")
					elseif tag_at (position, "MTrk") then
						position := position + 8
						al_file.extend (track_up_to (l_chunk_end, l_found + 1))
						l_found := l_found + 1
						position := l_chunk_end + 1
					else
						position := l_chunk_end + 1
					end
				end
				if not has_error and l_found < l_tracks then
					fail ("the header promises " + l_tracks.out + " tracks and the file holds " + l_found.out)
				end
				if not has_error then
					last_file := al_file
				end
			end
		end

	track_up_to (a_end, a_number: INTEGER): MIDI_TRACK
			-- The track whose events run from `position' to `a_end'.
		local
			l_tick: INTEGER_64
			l_running, l_status, l_data_1, l_data_2, l_type, l_length: INTEGER
			l_ended: BOOLEAN
		do
			create Result.make
			from until has_error or l_ended or position > a_end loop
				l_tick := l_tick + variable_quantity (a_end)
				if not has_error and position > a_end then
					fail ("track " + a_number.out + " ends between a time and its event")
				end
				if not has_error then
					l_status := byte (position)
					if l_status >= 0x80 then
						position := position + 1
					elseif l_running = 0 then
						fail ("track " + a_number.out + ": a data byte with no status before it, at byte " + (position - bytes.lower).out)
					else
						l_status := l_running
					end
				end
				if has_error then
						-- Nothing more.
				elseif l_status < 0xF0 then
					l_running := l_status
					l_data_1 := next_data_byte (a_end, a_number)
					l_data_2 := 0
					if l_status // 16 /= 0xC and l_status // 16 /= 0xD then
						l_data_2 := next_data_byte (a_end, a_number)
					end
					if not has_error then
						Result.extend (create {MIDI_EVENT}.make_channel (l_tick, l_status, l_data_1, l_data_2))
					end
				elseif l_status = 0xFF then
					l_running := 0
					if position > a_end then
						fail ("track " + a_number.out + ": a meta event is cut short")
					else
						l_type := byte (position)
						position := position + 1
						l_length := variable_quantity (a_end)
						if not has_error and then l_type > 127 then
							fail ("track " + a_number.out + ": meta event type " + l_type.out + " is over 127")
						elseif not has_error and then position + l_length - 1 > a_end then
							fail ("track " + a_number.out + ": a meta event runs past its track")
						elseif not has_error then
							Result.extend (create {MIDI_EVENT}.make_meta (l_tick, l_type, slice (position, l_length)))
							position := position + l_length
							l_ended := l_type = 0x2F
						end
					end
				elseif l_status = 0xF0 or l_status = 0xF7 then
					l_running := 0
					l_length := variable_quantity (a_end)
					if not has_error and then position + l_length - 1 > a_end then
						fail ("track " + a_number.out + ": a system-exclusive message runs past its track")
					elseif not has_error then
						Result.extend (create {MIDI_EVENT}.make_sysex (l_tick, l_status, slice (position, l_length)))
						position := position + l_length
					end
				else
					fail ("track " + a_number.out + ": status " + l_status.to_hex_string + " cannot appear in a file")
				end
			end
			Result.close
		ensure
			closed: Result.is_ended
		end

	next_data_byte (a_end, a_number: INTEGER): INTEGER
			-- The data byte at `position', moving past it.
		do
			if position > a_end then
				fail ("track " + a_number.out + ": a channel message is cut short")
			else
				Result := byte (position)
				position := position + 1
				if Result > 127 then
					fail ("track " + a_number.out + ": a channel message's data byte is " + Result.out + ", over 127")
					Result := 0
				end
			end
		ensure
			seven_bits: Result >= 0 and Result <= 127
		end

	variable_quantity (a_end: INTEGER): INTEGER
			-- The variable-length number at `position' (at most 4 bytes), moving past it.
		local
			l_byte, l_count: INTEGER
			l_done: BOOLEAN
		do
			from until l_done or has_error loop
				if position > a_end then
					fail ("a variable-length number runs past its track")
				elseif l_count = 4 then
					fail ("a variable-length number is longer than 4 bytes")
				else
					l_byte := byte (position)
					position := position + 1
					l_count := l_count + 1
					Result := Result * 128 + l_byte \\ 128
					l_done := l_byte < 128
				end
			end
		ensure
			fits: Result >= 0 and Result <= 0x0FFFFFFF
		end

feature {NONE} -- Bytes

	bytes: ARRAY [NATURAL_8]
			-- What is being read.

	position: INTEGER
			-- The index of the next byte to read.

	limit: INTEGER
			-- The index of the last byte of the MIDI file.

	byte (i: INTEGER): INTEGER
			-- The byte at index `i'.
		require
			inside: i >= bytes.lower and i <= bytes.upper
		do
			Result := bytes [i].to_integer_32
		end

	tag_at (i: INTEGER; a_tag: STRING_8): BOOLEAN
			-- Do the four bytes from `i' spell `a_tag'?
		require
			four_letters: a_tag.count = 4
		do
			Result := i >= bytes.lower and i + 3 <= limit and then
				across 0 |..| 3 as ic all byte (i + ic) = a_tag [ic + 1].code end
		end

	big_endian_16 (i: INTEGER): INTEGER
			-- The two bytes from `i', most significant first.
		require
			inside: i >= bytes.lower and i + 1 <= bytes.upper
		do
			Result := byte (i) * 256 + byte (i + 1)
		end

	big_endian_32 (i: INTEGER): INTEGER
			-- The four bytes from `i', most significant first (-1 when over 2^31 - 1).
		require
			inside: i >= bytes.lower and i + 3 <= bytes.upper
		do
			if byte (i) >= 128 then
				Result := -1
			else
				Result := ((byte (i) * 256 + byte (i + 1)) * 256 + byte (i + 2)) * 256 + byte (i + 3)
			end
		end

	little_endian_32 (i: INTEGER): INTEGER
			-- The four bytes from `i', least significant first (a RIFF length).
		do
			if i < bytes.lower or i + 3 > limit or else byte (i + 3) >= 128 then
				fail ("a RIFF chunk length is cut short or too large")
			else
				Result := ((byte (i + 3) * 256 + byte (i + 2)) * 256 + byte (i + 1)) * 256 + byte (i)
			end
		ensure
			not_negative: Result >= 0
		end

	slice (i, n: INTEGER): ARRAY [NATURAL_8]
			-- The `n' bytes from `i', indexed from 1.
		require
			inside: n = 0 or else (i >= bytes.lower and i + n - 1 <= bytes.upper)
		local
			k: INTEGER
		do
			create Result.make_filled (0, 1, n)
			from k := 0 until k >= n loop
				Result [k + 1] := bytes [i + k]
				k := k + 1
			end
		ensure
			count_n: Result.count = n
		end

	smpte_rate (a_high_byte: INTEGER): INTEGER
			-- The frame rate a division's high byte (a negative number) stands for, 0 if none.
		do
			inspect 256 - a_high_byte
			when 24, 25, 29, 30 then
				Result := 256 - a_high_byte
			else
				Result := 0
			end
		end

	fail (a_why: READABLE_STRING_GENERAL)
			-- Stop reading because of `a_why' (the first reason is kept).
		do
			if last_error.is_empty then
				last_error := a_why.as_string_32
			end
		ensure
			has_error: has_error
		end

invariant
	error_attached: last_error /= Void

end
