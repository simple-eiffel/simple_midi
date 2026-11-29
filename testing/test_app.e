note
	description: "[
		Test application for SIMPLE_MIDI (run from the library folder: the fixtures are in
		testing/fixtures). With arguments `--dump <file>...' it prints each file's notes
		instead, for checking against another reader over a corpus.
	]"
	author: "Larry Rix"

class
	TEST_APP

inherit
	ARGUMENTS_32

create
	make

feature {NONE} -- Initialization

	make
			-- Run every test and report, or dump files.
		local
			i: INTEGER
		do
			if argument_count >= 2 and then argument (1).same_string ("--dump") then
				from i := 2 until i > argument_count loop
					dump (argument (i))
					i := i + 1
				end
			else
				run_all
			end
		end

	run_all
			-- Run every test and report.
		do
			create lib_tests
			print ("Running SIMPLE_MIDI tests...%N%N")
			run_test (agent lib_tests.test_format_0_groove, "test_format_0_groove")
			run_test (agent lib_tests.test_tempo_change, "test_tempo_change")
			run_test (agent lib_tests.test_format_1_tracks, "test_format_1_tracks")
			run_test (agent lib_tests.test_smpte, "test_smpte")
			run_test (agent lib_tests.test_note_pairing, "test_note_pairing")
			run_test (agent lib_tests.test_missing_end_of_track, "test_missing_end_of_track")
			run_test (agent lib_tests.test_rmid, "test_rmid")
			run_test (agent lib_tests.test_bad_files, "test_bad_files")
			run_test (agent lib_tests.test_round_trip, "test_round_trip")
			run_test (agent lib_tests.test_build_and_write, "test_build_and_write")
			run_test (agent lib_tests.test_percussion_names, "test_percussion_names")
			print ("%N========================%N")
			print ("Results: " + passed.out + " passed, " + failed.out + " failed%N")
			if failed > 0 then
				print ("TESTS FAILED%N")
			else
				print ("ALL TESTS PASSED%N")
			end
		end

	dump (a_path: STRING_32)
			-- Print one line for the file and one per note: start and end ticks, start
			-- seconds, channel, key, velocity.
		local
			l_midi: SIMPLE_MIDI
		do
			create l_midi.make
			l_midi.read_file (a_path)
			if attached l_midi.last_file as f then
				print ("FILE " + f.format.out + " " + f.count.out + " " + f.notes.count.out + " " + f.last_tick.out + "%N")
				across f.notes as ic loop
					print (ic.start_tick.out + " " + ic.end_tick.out + " " + f.seconds_at (ic.start_tick).out + " "
						+ ic.channel.out + " " + ic.key.out + " " + ic.velocity.out + "%N")
				end
			else
				print ("ERROR " + l_midi.last_error.to_string_8 + "%N")
			end
		end

feature {NONE} -- Test Infrastructure

	lib_tests: LIB_TESTS
			-- The tests.
		attribute
			create Result
		end

	run_test (a_test: PROCEDURE; a_name: STRING)
			-- Run a single test.
		local
			l_failed: BOOLEAN
		do
			if not l_failed then
				print ("[RUN ] " + a_name + "%N")
				a_test.call (Void)
				passed := passed + 1
				print ("[PASS] " + a_name + "%N")
			end
		rescue
			l_failed := True
			failed := failed + 1
			print ("[FAIL] " + a_name + "%N")
			if attached (create {EXCEPTION_MANAGER}).last_exception as al_e and then attached al_e.description as al_why then
				print ("       why: " + al_why.to_string_8 + "%N")
			end
			retry
		end

	passed: INTEGER
	failed: INTEGER

end
