# haos

Writes Home Assistant OS (generic x86-64) to a PC's internal disk, run from an Ubuntu live USB:

    wget -qO- cnpartist.github.io/haos/i | sudo bash

It picks the newest release that has a generic x86-64 image, detects the internal (non-USB) disk, and asks for `JA` before erasing it.
