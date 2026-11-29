note
	description: "[
		One event of a Standard MIDI File track, at an absolute tick: a channel message
		(note on and off, controller, program, pressure, pitch bend), a meta event (tempo,
		time signature, text, end of track...) or a system-exclusive message.
	]"
	author: "Larry Rix"

class
	MIDI_EVENT

create
	make_channel, make_meta, make_sysex

feature {NONE} -- Initialization

	make_channel (a_tick: INTEGER_64; a_status, a_data_1, a_data_2: INTEGER)
			-- A channel message: `a_status' carries the kind (high four bits) and the
			-- channel (low four bits).
		require
			tick_not_negative: a_tick >= 0
			channel_status: a_status >= 0x80 and a_status <= 0xEF
			data_1_seven_bits: a_data_1 >= 0 and a_data_1 <= 127
			data_2_seven_bits: a_data_2 >= 0 and a_data_2 <= 127
			one_data_byte_kinds: (a_status // 16 = 0xC or a_status // 16 = 0xD) implies a_data_2 = 0
		do
			tick := a_tick
			status := a_status
			data_1 := a_data_1
			data_2 := a_data_2
			create data.make_empty
		ensure
			tick_set: tick = a_tick
			status_set: status = a_status
			data_1_set: data_1 = a_data_1
			data_2_set: data_2 = a_data_2
			channel_message: is_channel_message
		end

	make_meta (a_tick: INTEGER_64; a_type: INTEGER; a_data: ARRAY [NATURAL_8])
			-- A meta event of type `a_type' carrying a copy of `a_data'.
		require
			tick_not_negative: a_tick >= 0
			type_seven_bits: a_type >= 0 and a_type <= 127
		do
			tick := a_tick
			status := Meta_status
			meta_type := a_type
			data := packed (a_data)
		ensure
			tick_set: tick = a_tick
			meta: is_meta
			type_set: meta_type = a_type
			data_copied: data.count = a_data.count
		end

	make_sysex (a_tick: INTEGER_64; a_status: INTEGER; a_data: ARRAY [NATURAL_8])
			-- A system-exclusive message (`a_status' 0xF0) or an escaped
			-- continuation (0xF7), carrying a copy of `a_data'.
		require
			tick_not_negative: a_tick >= 0
			sysex_status: a_status = 0xF0 or a_status = 0xF7
		do
			tick := a_tick
			status := a_status
			data := packed (a_data)
		ensure
			tick_set: tick = a_tick
			sysex: is_sysex
			data_copied: data.count = a_data.count
		end

feature -- Access

	tick: INTEGER_64
			-- When, in ticks from the start of the track.

	status: INTEGER
			-- 0x80 to 0xEF for a channel message, 0xF0 or 0xF7 for system exclusive,
			-- 0xFF for a meta event.

	data_1: INTEGER
			-- A channel message's first data byte (the key of a note).

	data_2: INTEGER
			-- A channel message's second data byte (the velocity of a note).

	meta_type: INTEGER
			-- A meta event's type (0x51 tempo, 0x58 time signature, 0x2F end of track...).

	data: ARRAY [NATURAL_8]
			-- A meta event's or system-exclusive message's bytes, from index 1.

	kind: INTEGER
			-- A channel message's kind: 8 note off, 9 note on, 0xA key pressure,
			-- 0xB controller, 0xC program, 0xD channel pressure, 0xE pitch bend.
		require
			channel_message: is_channel_message
		do
			Result := status // 16
		ensure
			in_range: Result >= 8 and Result <= 0xE
		end

	channel: INTEGER
			-- A channel message's channel, 0 to 15 (General MIDI drums are on 9,
			-- which players call channel 10).
		require
			channel_message: is_channel_message
		do
			Result := status \\ 16
		ensure
			in_range: Result >= 0 and Result <= 15
		end

	key: INTEGER
			-- A note's key (for drums, which drum).
		require
			a_note: is_note_on or is_note_off
		do
			Result := data_1
		end

	velocity: INTEGER
			-- A note's velocity, 0 to 127.
		require
			a_note: is_note_on or is_note_off
		do
			Result := data_2
		end

	microseconds_per_quarter: INTEGER
			-- A tempo event's tempo.
		require
			tempo: is_tempo
		do
			Result := data [1].to_integer_32 * 65536 + data [2].to_integer_32 * 256 + data [3].to_integer_32
		ensure
			fits_three_bytes: Result >= 0 and Result <= 0xFFFFFF
		end

	numerator: INTEGER
			-- A time signature's beats in a bar.
		require
			time_signature: is_time_signature
		do
			Result := data [1].to_integer_32
		end

	denominator: INTEGER
			-- A time signature's note value of a beat (4 for a quarter note).
		require
			time_signature: is_time_signature
		local
			i: INTEGER
		do
			Result := 1
			from i := 1 until i > data [2].to_integer_32 or i > 30 loop
				Result := Result * 2
				i := i + 1
			end
		ensure
			positive: Result >= 1
		end

	text: STRING_8
			-- A text meta event's bytes, one character each (often Latin-1 or UTF-8).
		require
			text_event: is_text
		local
			i: INTEGER
		do
			create Result.make (data.count)
			from i := 1 until i > data.count loop
				Result.append_code (data [i].to_natural_32)
				i := i + 1
			end
		ensure
			same_length: Result.count = data.count
		end

feature -- Status report

	is_channel_message: BOOLEAN
			-- Is this a channel message?
		do
			Result := status < 0xF0
		end

	is_meta: BOOLEAN
			-- Is this a meta event?
		do
			Result := status = Meta_status
		end

	is_sysex: BOOLEAN
			-- Is this a system-exclusive message?
		do
			Result := status = 0xF0 or status = 0xF7
		end

	is_note_on: BOOLEAN
			-- Does a note start here (a note on with a velocity above 0)?
		do
			Result := is_channel_message and then kind = 9 and data_2 > 0
		end

	is_note_off: BOOLEAN
			-- Does a note end here (a note off, or a note on with velocity 0)?
		do
			Result := is_channel_message and then (kind = 8 or (kind = 9 and data_2 = 0))
		end

	is_tempo: BOOLEAN
			-- Is this a tempo change?
		do
			Result := is_meta and meta_type = 0x51 and data.count = 3
		end

	is_time_signature: BOOLEAN
			-- Is this a time signature?
		do
			Result := is_meta and meta_type = 0x58 and data.count >= 2
		end

	is_end_of_track: BOOLEAN
			-- Does the track end here?
		do
			Result := is_meta and meta_type = 0x2F
		end

	is_text: BOOLEAN
			-- Is this one of the text meta events (types 1 to 15: text, copyright,
			-- track name, instrument, lyric, marker, cue...)?
		do
			Result := is_meta and meta_type >= 1 and meta_type <= 15
		end

	is_track_name: BOOLEAN
			-- Is this a track (or sequence) name?
		do
			Result := is_meta and meta_type = 3
		end

	same_event (other: MIDI_EVENT): BOOLEAN
			-- Does `other' carry the same tick, message and bytes?
		do
			Result := tick = other.tick and status = other.status and data_1 = other.data_1
				and data_2 = other.data_2 and meta_type = other.meta_type
				and data.count = other.data.count
			if Result then
				Result := across 1 |..| data.count as ic all data [ic] = other.data [ic] end
			end
		end

feature -- Constants

	Meta_status: INTEGER = 0xFF
			-- The status byte of every meta event.

feature {NONE} -- Implementation

	packed (a_bytes: ARRAY [NATURAL_8]): ARRAY [NATURAL_8]
			-- A copy of `a_bytes' indexed from 1.
		local
			i: INTEGER
		do
			create Result.make_filled (0, 1, a_bytes.count)
			from i := 0 until i >= a_bytes.count loop
				Result [i + 1] := a_bytes [a_bytes.lower + i]
				i := i + 1
			end
		ensure
			same_count: Result.count = a_bytes.count
			from_one: Result.lower = 1
		end

invariant
	known_status: is_channel_message or is_sysex or is_meta
	channel_status_range: is_channel_message implies status >= 0x80
	data_from_one: data.lower = 1
	only_channel_messages_have_data_bytes: not is_channel_message implies (data_1 = 0 and data_2 = 0)

end
