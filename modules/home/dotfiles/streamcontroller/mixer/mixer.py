"""Shared state of the volume menu (all its keys use one Mixer).

The rows are a list that fills itself: Spotify and Discord always first
(also when closed, then dimmed), then every other program that plays sound
right now, the whole PC last. Three rows per page; "next" turns the page.

One worker thread does every read and write, one after the other, so the
keys never wait for a program. A step shows its new value at once
("pending") and is confirmed by the read after the write. Steps pressed
faster than the program answers are merged: the worker always writes the
newest pending value.
"""

import queue
import threading
import time

from loguru import logger

from . import sources

POLL_SECONDS = 2          # read the list and all values this often while shown
ROWS = 3


class Mixer:
    def __init__(self):
        self.entries = sources.FIXED_FIRST + sources.FIXED_LAST
        self.values = {}           # name -> (value, muted), None = not there
        self.pending = {}          # name -> value shown before it is confirmed
        self.before = {}           # name -> value before "mute" set it to 0
        self.page = 0
        self.version = 0           # bumped on every change, keys redraw then
        self.last_use = time.monotonic()
        self.return_page = None    # deck page the menu was opened from
        self._last_read = 0.0
        self._jobs = queue.Queue()
        self._queued = set()
        self._lock = threading.Lock()
        threading.Thread(target=self._work, daemon=True).start()

    # -- worker --------------------------------------------------------------

    def _queue(self, job) -> None:
        with self._lock:
            if job in self._queued:
                return
            self._queued.add(job)
        self._jobs.put(job)

    def _work(self) -> None:
        while True:
            job = self._jobs.get()
            with self._lock:
                self._queued.discard(job)
            kind, source = job
            try:
                if kind == "read":
                    self._read_all()
                elif kind == "write":
                    self._write(source)
                elif kind == "mute":
                    self._mute(source)
            except Exception as error:
                logger.error(f"Mixer: {kind} {getattr(source, 'name', '')} failed: {error}")
            self._last_read = time.monotonic()
            self.version += 1

    def _read_all(self) -> None:
        apps = sources.apps()
        if apps is None:                           # PipeWire not answering: keep the old list
            apps = [e for e in self.entries if isinstance(e, sources.App)]
        entries = sources.FIXED_FIRST + apps + sources.FIXED_LAST
        values = {entry.name: entry.read() for entry in entries}
        self.entries, self.values = entries, values
        self.page = min(self.page, self.pages() - 1)

    def _write(self, source) -> None:
        value = self.pending.get(source.name)
        if value is not None:
            state = self.values.get(source.name)
            if state and state[1] and not isinstance(source, (sources.Spotify, sources.Discord)):
                source.mute(False, None)           # turning it up unmutes
            source.write(value)
        self.values[source.name] = source.read()
        if self.pending.get(source.name) == value:
            self.pending.pop(source.name, None)

    def _mute(self, source) -> None:
        state = source.read()
        if state is None:
            self.values[source.name] = None
            return
        value, muted = state
        if not muted and value > 0:
            self.before[source.name] = value
        source.mute(not muted, self.before.get(source.name))
        self.pending.pop(source.name, None)
        self.values[source.name] = source.read()

    # -- rows and pages ------------------------------------------------------

    def pages(self) -> int:
        return max(1, -(-len(self.entries) // ROWS))

    def entry(self, row: int):
        """What row 0..2 of the current page shows, None = empty row."""
        index = self.page * ROWS + row
        return self.entries[index] if index < len(self.entries) else None

    def next_page(self) -> None:
        self.touch()
        self.page = (self.page + 1) % self.pages()
        self.version += 1
        self.refresh()

    def opened(self) -> None:
        self.touch()
        self.page = 0
        self.refresh()

    # -- used by the keys ----------------------------------------------------

    def touch(self) -> None:
        self.last_use = time.monotonic()

    def poke(self) -> None:
        """Called every second by the keys: keep the values fresh."""
        if not self._queued and time.monotonic() - self._last_read > POLL_SECONDS:
            self._queue(("read", None))

    def refresh(self) -> None:
        self._queue(("read", None))

    def value(self, name):
        if name in self.pending:
            return self.pending[name]
        state = self.values.get(name)
        return state[0] if state else None

    def muted(self, name) -> bool:
        if name in self.pending:
            return False
        state = self.values.get(name)
        return bool(state and state[1])

    def there(self, name) -> bool:
        return self.values.get(name) is not None

    def step(self, source, sign: int) -> bool:
        """One step up (+1) or down (-1), on the step grid. False = not there."""
        self.touch()
        now = self.value(source.name)
        if now is None:
            return False
        size = source.step
        if sign > 0:
            new = now - now % size + size
        else:
            new = ((now + size - 1) // size - 1) * size
        new = max(0, min(source.top, new))
        if new != now or self.muted(source.name):
            self.pending[source.name] = new
            self.version += 1
            self._queue(("write", source))
        return True

    def mute(self, source) -> bool:
        self.touch()
        if not self.there(source.name):
            return False
        self._queue(("mute", source))
        return True
