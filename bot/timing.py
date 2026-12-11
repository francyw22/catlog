"""Best-effort elapsed/ETA message. Never blocks source work or file delivery.

Only bounded anonymous duration samples are retained, in memory. No script,
user, channel, URL or filename is stored. ETA is not a deadline guarantee.
"""
from __future__ import annotations

import asyncio
from collections import deque
import statistics
import time

_SAMPLES = deque(maxlen=32)
_TASKS = set()


def clock(seconds):
    value = max(0, int(seconds))
    return f'{value // 60:02d}:{value % 60:02d}'


class DeliveryTimer:
    def __init__(self, send, *, jobs=1, ahead=0, interval=5.0, request_timeout=5.0):
        self.send = send
        self.jobs = max(1, jobs)
        self.left = self.jobs
        self.started = time.monotonic()
        self.active_at = None
        self.estimate = statistics.median(_SAMPLES) if _SAMPLES else None
        self.predicted = (self.started + self.estimate * (max(0, ahead) + self.jobs)
                          if self.estimate is not None else None)
        self.interval = max(0.05, interval)
        self.request_timeout = max(0.05, request_timeout)
        self.event = asyncio.Event()
        self.ended = None
        self.success = True

    def start(self):
        task = asyncio.create_task(self._run(), name='catlog-time-counter')
        _TASKS.add(task)
        task.add_done_callback(_TASKS.discard)
        return self

    def activate(self):
        if self.active_at is None:
            self.active_at = time.monotonic()
            if self.estimate is not None:
                self.predicted = self.active_at + self.estimate * self.jobs

    def finish_one(self, delivered=True):
        if self.ended is not None:
            return
        self.success = self.success and delivered
        self.left -= 1
        if self.left <= 0:
            self.ended = time.monotonic()
            if self.success and self.active_at is not None:
                _SAMPLES.append(max(0.001, (self.ended - self.active_at) / self.jobs))
            self.event.set()

    def text(self):
        now = self.ended if self.ended is not None else time.monotonic()
        elapsed = clock(now - self.started)
        if self.ended is not None:
            remaining = '00:00' if self.success else 'no disponible'
        elif self.predicted is None:
            remaining = 'calculando'
        elif self.predicted <= now:
            # Never count to zero while a file still has not been delivered,
            # or invent a new deadline when the sample-based ETA was exceeded.
            remaining = 'recalculando'
        else:
            remaining = '~' + clock(max(1, self.predicted - now))
        return f'⏱ {elapsed} transcurridos · Restante estimado: {remaining}'

    async def _run(self):
        try:
            message = await asyncio.wait_for(self.send(self.text()), self.request_timeout)
            last = None
            while True:
                if self.ended is None:
                    try:
                        await asyncio.wait_for(self.event.wait(), self.interval)
                    except asyncio.TimeoutError:
                        pass
                finished = self.ended is not None
                text = self.text()
                if text != last:
                    await asyncio.wait_for(message.edit(content=text), self.request_timeout)
                    last = text
                if finished:
                    return
        except asyncio.CancelledError:
            raise
        except Exception:
            # Missing permission, deleted message, API outage or rate limit:
            # abandon this optional UI, never retry the dump/file upload.
            return
