#!/usr/bin/env python3
"""Press and release Left Shift once through a temporary uinput keyboard (wakes an idle session)."""
import fcntl, os, struct, time

UI_SET_EVBIT, UI_SET_KEYBIT = 0x40045564, 0x40045565
UI_DEV_CREATE, UI_DEV_DESTROY = 0x5501, 0x5502
EV_SYN, EV_KEY, KEY_LEFTSHIFT = 0, 1, 42

fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
fcntl.ioctl(fd, UI_SET_KEYBIT, KEY_LEFTSHIFT)
# struct uinput_user_dev: name[80], input_id (4x u16), ff_effects_max u32, abs arrays 4x64 s32
dev = struct.pack('80sHHHHI', b'denniz-wake-key', 0x06, 0x1, 0x1, 1, 0) + b'\0' * (4 * 64 * 4)
os.write(fd, dev)
fcntl.ioctl(fd, UI_DEV_CREATE)
time.sleep(1.0)  # let libinput/phoc pick up the new device


def emit(t, c, v):
    now = time.time()
    os.write(fd, struct.pack('llHHi', int(now), int((now % 1) * 1e6), t, c, v))


emit(EV_KEY, KEY_LEFTSHIFT, 1); emit(EV_SYN, 0, 0)
time.sleep(0.05)
emit(EV_KEY, KEY_LEFTSHIFT, 0); emit(EV_SYN, 0, 0)
time.sleep(0.5)
fcntl.ioctl(fd, UI_DEV_DESTROY)
os.close(fd)
