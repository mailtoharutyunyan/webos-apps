"""Runs one shell command on a freshly rooted TV over its root telnet (port 23) and prints the output.

Homebrew Channel opens telnet without a password until it is turned off; tools/secure-tv.sh uses
this once, to put an SSH key on the TV.

Usage: python3 -I tools/tv-telnet.py <tv-ip> '<command>' [<seconds to wait for output>]
"""
import socket
import sys
import time

IAC, DONT, DO, WONT, WILL, SB, SE = 255, 254, 253, 252, 251, 250, 240


def run(host, command, wait):
    sock = socket.create_connection((host, 23), timeout=5)
    output = bytearray()

    def read_for(seconds):
        end = time.time() + seconds
        sock.settimeout(0.3)
        while time.time() < end:
            try:
                data = sock.recv(4096)
            except socket.timeout:
                continue
            if not data:
                return
            i = 0
            while i < len(data):
                if data[i] == IAC and i + 1 < len(data):
                    verb = data[i + 1]
                    if verb in (DO, DONT, WILL, WONT) and i + 2 < len(data):
                        # refuse every option: a plain byte stream is all that is needed
                        sock.send(bytes([IAC, WONT if verb in (DO, DONT) else DONT, data[i + 2]]))
                        i += 3
                        continue
                    if verb == SB:
                        end_sb = data.find(bytes([IAC, SE]), i)
                        i = end_sb + 2 if end_sb >= 0 else len(data)
                        continue
                    i += 2
                    continue
                output.append(data[i])
                i += 1

    read_for(1.5)
    sock.send(command.encode() + b'\n')
    read_for(wait)
    sock.close()
    return output.decode('utf-8', 'replace')


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    print(run(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 3.0))
