note
	description: "A stable merge sort of a list by a `before' agent (equal items keep their order)"
	author: "Larry Rix"

class
	MIDI_MERGE_SORT [G]

feature -- Basic operations

	sort (a_list: ARRAYED_LIST [G]; a_before: FUNCTION [G, G, BOOLEAN])
			-- Put `a_list' in the order `a_before' gives, keeping equal items in order.
		local
			l_from, l_to: ARRAY [G]
			l_swap: ARRAY [G]
			l_width, l_low, l_middle, l_high, i, j, k, n: INTEGER
		do
			n := a_list.count
			if n > 1 then
				l_from := a_list.to_array
				l_to := a_list.to_array
				from l_width := 1 until l_width >= n loop
					from l_low := 1 until l_low > n loop
						l_middle := (l_low + l_width).min (n + 1)
						l_high := (l_low + 2 * l_width).min (n + 1)
						from
							i := l_low
							j := l_middle
							k := l_low
						until
							k >= l_high
						loop
							if i < l_middle and then (j >= l_high or else not a_before (l_from [j], l_from [i])) then
								l_to [k] := l_from [i]
								i := i + 1
							else
								l_to [k] := l_from [j]
								j := j + 1
							end
							k := k + 1
						end
						l_low := l_high
					end
					l_swap := l_from
					l_from := l_to
					l_to := l_swap
					l_width := l_width * 2
				end
				from k := 1 until k > n loop
					a_list [k] := l_from [k]
					k := k + 1
				end
			end
		ensure
			same_count: a_list.count = old a_list.count
			in_order: across 2 |..| a_list.count as ic all not a_before (a_list [ic], a_list [ic - 1]) end
		end

end
