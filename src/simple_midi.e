note
	description: "[
		simple_midi: Standard MIDI Files for Eiffel. Read one (`read_file', then `last_file'
		or `last_error'), build or change one (MIDI_FILE, MIDI_TRACK, MIDI_EVENT), write it
		(`write_file'), and turn ticks into seconds (`{MIDI_FILE}.tempo_map'). Notes come
		paired (`{MIDI_FILE}.notes'); `percussion' names the General MIDI drum keys.
		Pure Eiffel: the same on every platform.
	]"
	author: "Larry Rix"

class
	SIMPLE_MIDI

create
	make

feature {NONE} -- Initialization

	make
			-- A MIDI facade with nothing read.
		do
			create reader.make
			create writer.make
			create percussion
			last_error := ""
		end

feature -- Access

	last_file: detachable MIDI_FILE
			-- The file the last `read_file' gave.
		do
			Result := reader.last_file
		end

	last_error: STRING_32
			-- Why the last read or write failed, empty when it succeeded.

	percussion: MIDI_PERCUSSION
			-- General MIDI drum names.

	new_file (a_format, a_ticks_per_quarter: INTEGER): MIDI_FILE
			-- An empty file to fill.
		require
			known_format: a_format >= 0 and a_format <= 2
			ticks_fit_fifteen_bits: a_ticks_per_quarter >= 1 and a_ticks_per_quarter <= 0x7FFF
		do
			create Result.make (a_format, a_ticks_per_quarter)
		end

	bytes_of (a_file: MIDI_FILE): ARRAY [NATURAL_8]
			-- `a_file' as Standard MIDI File bytes.
		do
			Result := writer.bytes_of (a_file)
		end

feature -- Status report

	has_error: BOOLEAN
			-- Did the last read or write fail?
		do
			Result := not last_error.is_empty
		end

feature -- Basic operations

	read_file (a_path: READABLE_STRING_GENERAL)
			-- Read the MIDI file at `a_path' into `last_file'.
		require
			path_not_empty: not a_path.is_empty
		do
			reader.read_file (a_path)
			last_error := reader.last_error
		ensure
			one_outcome: has_error = (last_file = Void)
		end

	read_bytes (a_bytes: ARRAY [NATURAL_8])
			-- Read MIDI file bytes into `last_file'.
		do
			reader.read_bytes (a_bytes)
			last_error := reader.last_error
		ensure
			one_outcome: has_error = (last_file = Void)
		end

	write_file (a_file: MIDI_FILE; a_path: READABLE_STRING_GENERAL)
			-- Write `a_file' to `a_path'.
		require
			path_not_empty: not a_path.is_empty
		do
			writer.write_file (a_file, a_path)
			last_error := writer.last_error
		end

feature {NONE} -- Implementation

	reader: MIDI_READER
			-- Reads files.

	writer: MIDI_WRITER
			-- Writes files.

end
