note
	description: "A note: a note on paired with the note off that ends it, in one track"
	author: "Larry Rix"

class
	MIDI_NOTE

create
	make

feature {NONE} -- Initialization

	make (a_track, a_channel, a_key, a_velocity: INTEGER; a_start_tick: INTEGER_64; a_serial: INTEGER)
			-- A note starting at `a_start_tick', not yet ended.
		require
			track_positive: a_track >= 1
			channel_range: a_channel >= 0 and a_channel <= 15
			key_range: a_key >= 0 and a_key <= 127
			velocity_range: a_velocity >= 1 and a_velocity <= 127
			start_not_negative: a_start_tick >= 0
		do
			track := a_track
			channel := a_channel
			key := a_key
			velocity := a_velocity
			start_tick := a_start_tick
			end_tick := a_start_tick
			serial := a_serial
		ensure
			track_set: track = a_track
			channel_set: channel = a_channel
			key_set: key = a_key
			velocity_set: velocity = a_velocity
			start_set: start_tick = a_start_tick
			no_length_yet: end_tick = start_tick
		end

feature -- Access

	track: INTEGER
			-- Which track of the file.

	channel: INTEGER
			-- 0 to 15 (General MIDI drums: 9).

	key: INTEGER
			-- Which key (for drums, which drum).

	velocity: INTEGER
			-- How hard, 1 to 127.

	start_tick: INTEGER_64
			-- Where it starts.

	end_tick: INTEGER_64
			-- Where it ends.

	serial: INTEGER
			-- Its place in the order the file was read, to keep sorting stable.

feature {MIDI_FILE} -- Element change

	set_end_tick (a_tick: INTEGER_64)
			-- End the note at `a_tick'.
		require
			not_before_start: a_tick >= start_tick
		do
			end_tick := a_tick
		ensure
			end_set: end_tick = a_tick
		end

invariant
	ends_after_start: end_tick >= start_tick
	key_range: key >= 0 and key <= 127
	velocity_range: velocity >= 1 and velocity <= 127

end
