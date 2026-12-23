"""Talks to OBS on this computer through the remote control it comes with (obs-websocket, version 5).
Standard library only. OBS is opened with a password made for that run; the saved one is never read."""
import base64, hashlib, json, os, secrets, socket, struct, time


class Obs:
    def __init__(self, password, port, host="127.0.0.1", timeout=15):
        self.sock = socket.create_connection((host, port), timeout)
        self.left = b""
        key = base64.b64encode(os.urandom(16)).decode()
        self.sock.sendall((f"GET / HTTP/1.1\r\nHost: {host}:{port}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                           f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Protocol: obswebsocket.json\r\n\r\n").encode())
        while b"\r\n\r\n" not in self.left:
            self.left += self._more()
        head, self.left = self.left.split(b"\r\n\r\n", 1)
        if b" 101 " not in head.split(b"\r\n")[0]:
            raise RuntimeError("OBS did not accept the connection")
        hello = self._next()["d"]
        me = {"rpcVersion": 1, "eventSubscriptions": 0}
        if "authentication" in hello:
            me["authentication"] = answer(password, hello["authentication"])
        self._send({"op": 1, "d": me})
        if self._next()["op"] != 2:
            raise RuntimeError("OBS refused the password")

    def _more(self):
        got = self.sock.recv(65536)
        if not got:
            raise ConnectionError("OBS closed the connection")
        return got

    def _take(self, count):
        while len(self.left) < count:
            self.left += self._more()
        out, self.left = self.left[:count], self.left[count:]
        return out

    def _send(self, message, op=1):
        data = message if isinstance(message, bytes) else json.dumps(message).encode()
        mask = os.urandom(4)
        size = len(data)
        head = bytes([0x80 | op])
        head += bytes([0x80 | size]) if size < 126 else bytes([0xFE]) + struct.pack(">H", size) if size < 65536 else bytes([0xFF]) + struct.pack(">Q", size)
        self.sock.sendall(head + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(data)))

    def _next(self):
        whole = b""
        while True:
            a, b = self._take(2)
            size = b & 0x7F
            if size == 126:
                size = struct.unpack(">H", self._take(2))[0]
            elif size == 127:
                size = struct.unpack(">Q", self._take(8))[0]
            data = self._take(size)
            op = a & 0x0F
            if op == 9:
                self._send(data, 10)
            elif op == 8:
                raise ConnectionError("OBS closed the connection: " + data[2:].decode(errors="replace"))
            elif op in (0, 1, 2):
                whole += data
                if a & 0x80:
                    return json.loads(whole)

    def ask(self, request, **data):
        """One request. While OBS is changing profile or scenes it answers "not ready" (207), so that waits."""
        until = time.time() + 30
        while True:
            status, answered = self._once(request, data)
            if status["result"]:
                return answered
            if status["code"] != 207 or time.time() > until:
                raise RuntimeError(f"OBS said no to {request}: {status.get('comment', status['code'])}")
            time.sleep(0.5)

    def _once(self, request, data):
        mine = secrets.token_hex(6)
        self._send({"op": 6, "d": {"requestType": request, "requestId": mine, "requestData": data}})
        while True:
            got = self._next()
            if got["op"] == 7 and got["d"]["requestId"] == mine:
                return got["d"]["requestStatus"], got["d"].get("responseData") or {}

    def close(self):
        try:
            self._send(b"", 8)
        finally:
            self.sock.close()


def answer(password, asked):
    def sha(text):
        return base64.b64encode(hashlib.sha256(text.encode()).digest()).decode()
    return sha(sha(password + asked["salt"]) + asked["challenge"])
