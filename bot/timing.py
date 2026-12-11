"""Elapsed/ETA message with same-message attachment delivery.

Source work runs immediately; attachment editing waits for the initial message.

Only bounded anonymous duration samples are retained, in memory. No script,
user, channel, URL or filename is stored. ETA is not a deadline guarantee.
"""
from __future__ import annotations

import asyncio
from collections import deque
import statistics
import os
import math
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
        try:
            initial = float(os.environ.get('CATLOG_ETA_SECONDS', '30'))
            if not math.isfinite(initial):
                raise ValueError()
        except (ValueError, TypeError):
            initial = 30.0
        self.estimate = max(5.0, min(1800.0, statistics.median(_SAMPLES) if _SAMPLES else initial))
        self.predicted = self.started + self.estimate * (max(0, ahead) + self.jobs)
        self.interval = max(0.05, interval)
        self.request_timeout = max(0.05, request_timeout)
        self.event = asyncio.Event()
        self.ended = None
        self.success = True
        self._ready = asyncio.Event()
        self._edit_lock = asyncio.Lock()
        self._message = None
        self._attachments = []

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
            remaining = '00:00' if self.success else 'Unavailable'
        else:
            if self.predicted <= now:
                # A heuristic ETA, not a deadline: revise its short horizon
                # on an overrun rather than leaving a permanent placeholder.
                self.predicted = now + max(5.0, min(30.0, (now - self.started) * 0.25))
            remaining = '~' + clock(max(1, math.ceil(self.predicted - now)))
        return f'⏱ Elapsed: {elapsed} · Estimated remaining: {remaining}'

    async def attach(self, files):
        """Attach output to the original timer. False only before an upload is attempted.

        Do not retry an uncertain upload: the API may have accepted the edit
        even when its reply was lost. Retain previous attachments on batches.
        """
        try:
            await asyncio.wait_for(self._ready.wait(), self.request_timeout + 0.5)
        except asyncio.TimeoutError:
            return False
        if self._message is None:
            return False
        async with self._edit_lock:
            if len(self._attachments) + len(files) > 10:
                return False  # Discord's per-message attachment limit.
            updated = await self._message.edit(content=self.text(),
                attachments=[*self._attachments, *files])
            self._attachments = list(updated.attachments)
        return True

    async def _run(self):
        try:
            try:
                self._message = await asyncio.wait_for(self.send(self.text()), self.request_timeout)
            finally:
                self._ready.set()
            last = None
            while True:
                if self.ended is None:
                    try:
                        await asyncio.wait_for(self.event.wait(), self.interval)
                    except asyncio.TimeoutError:
                        pass
                async with self._edit_lock:
                    finished = self.ended is not None
                    text = self.text()
                    if text != last:
                        await asyncio.wait_for(self._message.edit(content=text), self.request_timeout)
                        last = text
                if finished:
                    return
        except asyncio.CancelledError:
            raise
        except Exception:
            # Counter UI failure must not retry the dump or an uncertain upload.
            return
