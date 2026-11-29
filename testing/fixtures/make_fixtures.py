"""Build simple_midi's test files byte by byte (no MIDI library), so the tests check the
reader against the Standard MIDI File specification, not against another reader.

Run from this folder: python make_fixtures.py
"""
import struct


def vlq(n):
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.insert(0, (n & 0x7F) | 0x80)
        n >>= 7
    return bytes(out)


def chunk(tag, body):
    return tag + struct.pack('>I', len(body)) + body


def header(fmt, ntracks, division_bytes):
    return chunk(b'MThd', struct.pack('>HH', fmt, ntracks) + division_bytes)


def tpq(n):
    return struct.pack('>H', n)


def track(events):
    """events: list of (delta, raw bytes after the delta)."""
    return chunk(b'MTrk', b''.join(vlq(d) + e for d, e in events))


END = b'\xff\x2f\x00'


def groove_format0():
    """Format 0, 480 ticks a quarter, 4/4. Bar 1 at 120 BPM, bar 2 at 100 BPM.
    Kick (36) on 1 and 3, snare (38) on 2 and 4, closed hi-hat (42) on every eighth.
    Running status carries the notes after the first; offs are note-ons with velocity 0
    except the snare's, which are real note offs (0x89)."""
    ev = []
    ev.append((0, b'\xff\x03\x06Groove'))
    ev.append((0, b'\xff\x58\x04\x04\x02\x18\x08'))
    ev.append((0, b'\xff\x51\x03\x07\xa1\x20'))  # 500000
    t = 0
    status = None
    for bar in range(2):
        for eighth in range(8):
            at = bar * 1920 + eighth * 240
            if bar == 1 and eighth == 0:
                # tempo change at the bar line: 600000 (100 BPM); cancels nothing (meta cancels running status)
                ev.append((at - t, b'\xff\x51\x03\x09\x27\xc0'))
                t = at
                status = None
            notes = [42]
            if eighth in (0, 4):
                notes.append(36)
            if eighth in (2, 6):
                notes.append(38)
            for k in notes:
                vel = 100 if k != 42 else 80
                raw = bytes([k, vel])
                if status != 0x99:
                    raw = b'\x99' + raw
                    status = 0x99
                ev.append((at - t, raw))
                t = at
            off_at = at + 120
            for k in notes:
                if k == 38:
                    ev.append((off_at - t, b'\x89' + bytes([k, 64])))
                    status = 0x89
                else:
                    raw = bytes([k, 0])
                    if status != 0x99:
                        raw = b'\x99' + raw
                        status = 0x99
                    ev.append((off_at - t, raw))
                t = off_at
    ev.append((3840 - t, END))
    return header(0, 1, tpq(480)) + track(ev)


def format1():
    """Format 1, 96 ticks a quarter. Track 1: tempo 150 BPM (400000), 3/4, a name.
    An unknown chunk 'XFIH' sits between the tracks and must be skipped.
    Track 2 'Drums': a program change (one data byte) then running status carries a
    second program change; a pitch bend on channel 0; a sysex; then six crash (49)
    notes, one per beat, each 48 ticks long."""
    t1 = [(0, b'\xff\x03\x05Tempo'), (0, b'\xff\x51\x03\x06\x1a\x80'),
          (0, b'\xff\x58\x04\x03\x02\x18\x08'), (576, END)]
    t2 = [(0, b'\xff\x03\x05Drums'), (0, b'\xc9\x00'), (0, b'\x19'),
          (0, b'\xe0\x00\x40'), (0, b'\xf0\x05\x7e\x7f\x09\x01\xf7')]
    t = 0
    for beat in range(6):
        at = beat * 96
        t2.append((at - t, b'\x99\x31\x7f'))
        t2.append((48, b'\x89\x31\x00'))
        t = at + 48
    t2.append((0, END))
    return (header(1, 2, tpq(96)) + track(t1) + chunk(b'XFIH', b'\x01\x02\x03')
            + track(t2))


def smpte():
    """Format 0, SMPTE 25 frames a second, 40 ticks a frame: 1000 ticks a second.
    Two snare notes at ticks 0 and 1500 (0.0 and 1.5 seconds)."""
    division = bytes([256 - 25, 40])
    ev = [(0, b'\x99\x26\x64'), (100, b'\x26\x00'), (1400, b'\x26\x64'),
          (100, b'\x26\x00'), (0, END)]
    return header(0, 1, division) + track(ev)


def no_end():
    """Format 0 whose track lacks its end-of-track event: the reader closes it."""
    ev = [(0, b'\x99\x24\x64'), (240, b'\x24\x00')]
    return header(0, 1, tpq(480)) + track(ev)


def overlapping():
    """Two note-ons of the same key before any off: the first off ends the first
    note, the second off the second. A note left open ends at the track's end."""
    ev = [(0, b'\x99\x2a\x50'), (10, b'\x2a\x51'), (10, b'\x2a\x00'), (10, b'\x2a\x00'),
          (0, b'\x2e\x60'), (100, END)]
    return header(0, 1, tpq(480)) + track(ev)


def rmid(inner):
    data = b'data' + struct.pack('<I', len(inner)) + inner   # RIFF lengths are little-endian
    if len(inner) % 2:
        data += b'\x00'
    body = b'RMID' + data
    return b'RIFF' + struct.pack('<I', len(body)) + body


def write(name, data):
    with open(name, 'wb') as f:
        f.write(data)
    print(name, len(data), 'bytes')


g = groove_format0()
f1 = format1()
write('groove_format0.mid', g)
write('format1.mid', f1)
write('smpte25.mid', smpte())
write('no_end_of_track.mid', no_end())
write('overlapping.mid', overlapping())
write('format1.rmi', rmid(f1))
# Broken files
write('bad_cut_short.mid', f1[: len(f1) - 20])
write('bad_not_midi.mid', b'RIFF....WAVEfmt ')
write('bad_no_status.mid', header(0, 1, tpq(480)) + track([(0, b'\x24\x64'), (0, END)]))
# a delta time of five bytes (the limit is four)
write('bad_long_number.mid', header(0, 1, tpq(480)) + chunk(b'MTrk', b'\x81\x81\x81\x81\x01\x99\x24\x64\x00' + END))
write('bad_missing_track.mid', header(1, 3, tpq(96)) + track([(0, END)]) + track([(0, END)]))
