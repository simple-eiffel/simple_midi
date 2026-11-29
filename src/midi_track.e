note
	description: "One track of a Standard MIDI File: its events in tick order"
	author: "Larry Rix"

class
	MIDI_TRACK

inherit
	ITERABLE [MIDI_EVENT]

create
	make

feature {NONE} -- Initialization

	make
			-- An empty track.
		do
			create items.make (64)
		ensure
			empty: count = 0
		end

feature -- Access

	count: INTEGER
			-- How many events.
		do
			Result := items.count
		end

	i_th alias "[]" (i: INTEGER): MIDI_EVENT
			-- The `i'-th event, in tick order.
		require
			valid_index: i >= 1 and i <= count
		do
			Result := items [i]
		end

	last_tick: INTEGER_64
			-- The tick of the last event, 0 when there is none.
		do
			if not items.is_empty then
				Result := items.last.tick
			end
		ensure
			not_negative: Result >= 0
		end

	name: STRING_8
			-- The first track name in the track, empty when there is none.
		do
			Result := ""
			across items as ic until not Result.is_empty loop
				if ic.is_track_name then
					Result := ic.text
				end
			end
		end

	new_cursor: INDEXABLE_ITERATION_CURSOR [MIDI_EVENT]
			-- The events in order.
		do
			Result := items.new_cursor
		end

feature -- Status report

	is_ended: BOOLEAN
			-- Does the track close with an end-of-track event?
		do
			Result := not items.is_empty and then items.last.is_end_of_track
		end

	same_track (other: MIDI_TRACK): BOOLEAN
			-- Do both tracks hold the same events?
		do
			Result := count = other.count and then
				across 1 |..| count as ic all items [ic].same_event (other [ic]) end
		end

feature -- Element change

	extend (a_event: MIDI_EVENT)
			-- Add `a_event' at the end.
		require
			in_tick_order: a_event.tick >= last_tick
			not_after_the_end: not is_ended
		do
			items.extend (a_event)
		ensure
			one_more: count = old count + 1
			added_last: i_th (count) = a_event
		end

	close
			-- End the track at its last tick, unless it has ended.
		do
			if not is_ended then
				items.extend (create {MIDI_EVENT}.make_meta (last_tick, 0x2F, create {ARRAY [NATURAL_8]}.make_empty))
			end
		ensure
			ended: is_ended
			tick_kept: last_tick = old last_tick
		end

feature {NONE} -- Implementation

	items: ARRAYED_LIST [MIDI_EVENT]
			-- The events.

end
