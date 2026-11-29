note
	description: "[
		The General MIDI Level 1 percussion key map: on channel 10 (9 counting from 0) each
		key from 35 to 81 is one drum or percussion sound. Names as in the General MIDI
		article (en.wikipedia.org/wiki/General_MIDI, Percussion, read raw 2026-11-29).
	]"
	author: "Larry Rix"

class
	MIDI_PERCUSSION

feature -- Access

	name (a_key: INTEGER): STRING_8
			-- The sound key `a_key' plays on the drum channel ("Key 30" outside the map).
		do
			if has (a_key) then
				Result := names [a_key - First_key + 1]
			else
				Result := "Key " + a_key.out
			end
		ensure
			not_empty: not Result.is_empty
		end

feature -- Status report

	has (a_key: INTEGER): BOOLEAN
			-- Is `a_key' in the General MIDI percussion map?
		do
			Result := a_key >= First_key and a_key <= Last_key
		end

feature -- Constants

	Drum_channel: INTEGER = 9
			-- The drum channel, counting from 0 (players call it channel 10).

	First_key: INTEGER = 35
	Last_key: INTEGER = 81

	Acoustic_bass_drum: INTEGER = 35
	Bass_drum_1: INTEGER = 36
	Side_stick: INTEGER = 37
	Acoustic_snare: INTEGER = 38
	Hand_clap: INTEGER = 39
	Electric_snare: INTEGER = 40
	Low_floor_tom: INTEGER = 41
	Closed_hi_hat: INTEGER = 42
	High_floor_tom: INTEGER = 43
	Pedal_hi_hat: INTEGER = 44
	Low_tom: INTEGER = 45
	Open_hi_hat: INTEGER = 46
	Low_mid_tom: INTEGER = 47
	High_mid_tom: INTEGER = 48
	Crash_cymbal_1: INTEGER = 49
	High_tom: INTEGER = 50
	Ride_cymbal_1: INTEGER = 51
	Chinese_cymbal: INTEGER = 52
	Ride_bell: INTEGER = 53
	Tambourine: INTEGER = 54
	Splash_cymbal: INTEGER = 55
	Cowbell: INTEGER = 56
	Crash_cymbal_2: INTEGER = 57
	Ride_cymbal_2: INTEGER = 59

feature {NONE} -- Implementation

	names: ARRAY [STRING_8]
			-- The names of keys 35 to 81, in order.
		once
			Result := <<"Acoustic Bass Drum", "Bass Drum 1", "Side Stick", "Acoustic Snare", "Hand Clap",
				"Electric Snare", "Low Floor Tom", "Closed Hi-Hat", "High Floor Tom", "Pedal Hi-Hat",
				"Low Tom", "Open Hi-Hat", "Low-Mid Tom", "High-Mid Tom", "Crash Cymbal 1",
				"High Tom", "Ride Cymbal 1", "Chinese Cymbal", "Ride Bell", "Tambourine",
				"Splash Cymbal", "Cowbell", "Crash Cymbal 2", "Vibraslap", "Ride Cymbal 2",
				"High Bongo", "Low Bongo", "Mute High Conga", "Open High Conga", "Low Conga",
				"High Timbale", "Low Timbale", "High Agogo", "Low Agogo", "Cabasa",
				"Maracas", "Short Whistle", "Long Whistle", "Short Guiro", "Long Guiro",
				"Claves", "High Woodblock", "Low Woodblock", "Mute Cuica", "Open Cuica",
				"Mute Triangle", "Open Triangle">>
		ensure
			one_per_key: Result.count = Last_key - First_key + 1
		end

end
