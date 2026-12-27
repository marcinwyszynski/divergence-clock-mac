#!/usr/bin/env python3
"""Control a Neonworks Divergence Clock over Bluetooth LE.

Protocol recovered from the NEONWORKS V1.2 Android app (a wrapped WeChat
mini-program). Commands are ASCII strings written to the characteristic whose
UUID starts with 0000FFF2. The app sends each string in a buffer twice the
string's length, zero padded, and this tool does the same.
"""
import argparse
import asyncio
import datetime
import json
import os
import sys

from bleak import BleakClient, BleakScanner

HERE = os.path.dirname(os.path.abspath(__file__))
CONFIG = os.path.join(HERE, "clock.json")

WRITE_PREFIX = "0000fff2"

# Commands the app's "Model" tab sends.
SIMPLE = {
    "time": "TIMT",        # Time Display: back to showing the time
    "date": "TIMY",        # Date Display (on the author's clock this freezes the display until TIMT)
    "dm": "TIMG2",         # DM Time Display: divergence-meter style time format
    "standard": "TIMG1",   # Standard Time Display: three groups of two digits
    "refresh": "TIMR1",    # Divergence Refresh: random world lines, 1 s each
    "scroll": "TIMR2",     # Sequential Rollover Display
    "reset": "TIMRe",      # Divergence Reset: reboots the clock
    "on": "TIMO1",         # "Divergence Start" switch on
    "off": "TIMO0",        # "Divergence Start" switch off
}


def encode(cmd: str) -> bytes:
    """Same bytes as the app's str2ab(): the text, then as many zero bytes."""
    raw = cmd.encode("latin-1")
    return raw + bytes(len(raw))


def sync_command(now=None) -> str:
    """TIMS + YYMMDD + weekday(1=Mon..7=Sun) + HHMMSS, as the app builds it."""
    now = now or datetime.datetime.now()
    return "TIMS" + now.strftime("%y%m%d") + str(now.isoweekday()) + now.strftime("%H%M%S")


def color_command(r: int, g: int, b: int) -> str:
    """TIML + three two-digit values, each 0..31, sent in the order red, blue, green.

    The app labels the fields R, G, B, but on the real clock the middle field drives blue.
    """
    for v in (r, g, b):
        if not 0 <= v <= 31:
            raise SystemExit("colour values must be 0..31")
    return "TIML%02d%02d%02d" % (r, b, g)


def expand(commands):
    """Backup files store the time as SYNC_NOW or SYNC_OFFSET:<seconds> so restores stay current."""
    out = []
    for c in commands:
        if c == "SYNC_NOW":
            out.append(sync_command())
        elif c.startswith("SYNC_OFFSET:"):
            delta = datetime.timedelta(seconds=int(c.split(":", 1)[1]))
            out.append(sync_command(datetime.datetime.now() + delta))
        else:
            out.append(c)
    return out


def build_backup(args) -> dict:
    """The clock cannot report its settings, so a backup is the observed state plus the commands that recreate it."""
    cmds, unknown = [], []
    if args.power == "on":
        cmds.append("TIMO1")
    if args.clock_time == "correct":
        cmds.append("SYNC_NOW")
    elif args.clock_time and args.clock_time.startswith("offset:"):
        cmds.append("SYNC_OFFSET:" + args.clock_time.split(":", 1)[1])
    else:
        unknown.append("time")
    if args.format in ("standard", "dm"):
        cmds.append(SIMPLE[args.format])
    else:
        unknown.append("format")
    if args.mode in ("time", "date", "refresh", "scroll"):
        cmds.append(SIMPLE[args.mode])
    else:
        unknown.append("mode")
    if args.led:
        cmds.append(color_command(*args.led))
    else:
        unknown.append("led colour")
    if args.power == "off":
        cmds.append("TIMO0")
    elif args.power != "on":
        unknown.append("power switch")
    return {
        "taken": datetime.datetime.now().isoformat(timespec="seconds"),
        "address": load_config().get("address"),
        "observed": {"power": args.power, "mode": args.mode, "format": args.format,
                     "led": args.led, "clock_time": args.clock_time, "note": args.note},
        "not_captured": unknown,
        "restore_commands": cmds,
    }


def load_config() -> dict:
    if os.path.exists(CONFIG):
        with open(CONFIG) as f:
            return json.load(f)
    return {}


def save_config(cfg: dict) -> None:
    with open(CONFIG, "w") as f:
        json.dump(cfg, f, indent=2)


async def with_retry(make, seconds=90):
    """macOS reports Bluetooth as unavailable until its permission prompt is answered."""
    deadline = asyncio.get_event_loop().time() + seconds
    while True:
        try:
            return await make()
        except Exception as e:  # noqa: BLE001
            text = str(e).lower()
            waiting = "turned off" in text or "not authorized" in text or "unauthorized" in text
            if not waiting or asyncio.get_event_loop().time() > deadline:
                raise
            print(f"waiting for Bluetooth access ({e})", flush=True)
            await asyncio.sleep(3)


async def scan(seconds: float):
    found = await with_retry(lambda: BleakScanner.discover(timeout=seconds, return_adv=True))
    rows = sorted(found.values(), key=lambda p: -(p[1].rssi or -999))
    out = []
    for dev, adv in rows:
        out.append({
            "address": dev.address,
            "name": adv.local_name or dev.name or "",
            "rssi": adv.rssi,
            "services": list(adv.service_uuids),
            "manufacturer": {str(k): v.hex() for k, v in adv.manufacturer_data.items()},
        })
    return out


def show(data: bytes) -> str:
    text = "".join(chr(b) if 32 <= b < 127 else "." for b in data)
    return f"{data.hex()}  |{text}|"


async def connect(address: str) -> BleakClient:
    client = BleakClient(address, timeout=20.0)
    await with_retry(client.connect)
    return client


def pick_chars(client: BleakClient):
    """Mirror the app: write char is FFF2, notify char is the last notify/indicate one."""
    write = notify = None
    for svc in client.services:
        for ch in svc.characteristics:
            if ch.uuid.lower().startswith(WRITE_PREFIX) and (
                "write" in ch.properties or "write-without-response" in ch.properties
            ):
                write = ch
            if "notify" in ch.properties or "indicate" in ch.properties:
                if write is None or ch.service_uuid == write.service_uuid or notify is None:
                    notify = ch
    return write, notify


async def info(address: str, listen: float):
    """Read-only: list services, read what is readable, listen for notifications."""
    client = await connect(address)
    result = {"address": address, "taken": datetime.datetime.now().isoformat(timespec="seconds"),
              "services": [], "notifications": []}
    try:
        for svc in client.services:
            s = {"uuid": svc.uuid, "description": svc.description, "characteristics": []}
            for ch in svc.characteristics:
                c = {"uuid": ch.uuid, "properties": list(ch.properties),
                     "max_write_without_response": ch.max_write_without_response_size}
                if "read" in ch.properties:
                    try:
                        c["value"] = show(bytes(await client.read_gatt_char(ch)))
                    except Exception as e:  # noqa: BLE001
                        c["read_error"] = str(e)
                c["descriptors"] = [d.uuid for d in ch.descriptors]
                s["characteristics"].append(c)
            result["services"].append(s)

        def on_notify(ch, data):
            line = {"t": datetime.datetime.now().isoformat(timespec="milliseconds"),
                    "char": ch.uuid, "data": show(bytes(data))}
            result["notifications"].append(line)
            print("RX", line, flush=True)

        subscribed = []
        for svc in client.services:
            for ch in svc.characteristics:
                if "notify" in ch.properties or "indicate" in ch.properties:
                    try:
                        await client.start_notify(ch, on_notify)
                        subscribed.append(ch.uuid)
                    except Exception as e:  # noqa: BLE001
                        print("could not subscribe", ch.uuid, e)
        result["subscribed"] = subscribed
        await asyncio.sleep(listen)
    finally:
        await client.disconnect()
    return result


async def send(address: str, commands, listen: float, gap: float):
    client = await connect(address)
    log = []
    try:
        write, notify = pick_chars(client)
        if write is None:
            raise SystemExit("this device has no FFF2 write characteristic; is it the clock?")

        def on_notify(ch, data):
            entry = {"t": datetime.datetime.now().isoformat(timespec="milliseconds"),
                     "dir": "RX", "data": show(bytes(data))}
            log.append(entry)
            if b"DS18B20" not in bytes(data):  # the clock repeats this sensor error every second or so
                print("RX", entry["data"], flush=True)

        if notify is not None:
            await client.start_notify(notify, on_notify)
        with_response = "write" in write.properties
        for cmd in commands:
            await client.write_gatt_char(write, encode(cmd), response=with_response)
            log.append({"t": datetime.datetime.now().isoformat(timespec="milliseconds"),
                        "dir": "TX", "data": cmd})
            print("TX", cmd, flush=True)
            await asyncio.sleep(gap)
        await asyncio.sleep(listen)
    finally:
        await client.disconnect()
    return log


def address_from(args) -> str:
    addr = args.address or load_config().get("address")
    if not addr:
        raise SystemExit("no clock address yet: run `scan`, then `use <address>`")
    return addr


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--address", help="clock address (defaults to the one saved by `use`)")
    p.add_argument("--listen", type=float, default=2.0, help="seconds to keep listening for replies")
    sub = p.add_subparsers(dest="cmd", required=True)

    sp = sub.add_parser("scan", help="list nearby Bluetooth LE devices")
    sp.add_argument("--seconds", type=float, default=8.0)
    sp = sub.add_parser("use", help="remember which device is the clock")
    sp.add_argument("addr")
    sub.add_parser("info", help="read-only dump of the clock's services and readable values")
    for name, code in SIMPLE.items():
        sub.add_parser(name, help=f"send {code}")
    sub.add_parser("sync", help="set the clock to this Mac's current time")
    sp = sub.add_parser("settime", help="set an arbitrary date and time")
    sp.add_argument("when", help="ISO date-time, e.g. 2010-07-28T12:56:00")
    sp = sub.add_parser("color", help="base LED colour, each value 0..31")
    sp.add_argument("r", type=int)
    sp.add_argument("g", type=int)
    sp.add_argument("b", type=int)
    sp = sub.add_parser("raw", help="send any command strings as-is")
    sp.add_argument("commands", nargs="+")
    sp.add_argument("--gap", type=float, default=0.6, help="seconds between commands")
    sp = sub.add_parser("backup", help="record the clock's current state (as observed) to a file")
    sp.add_argument("--power", choices=["on", "off"])
    sp.add_argument("--mode", choices=["time", "date", "refresh", "scroll"])
    sp.add_argument("--format", choices=["standard", "dm"])
    sp.add_argument("--led", type=int, nargs=3, metavar=("R", "G", "B"))
    sp.add_argument("--clock-time", help="'correct' or 'offset:<seconds>' relative to this Mac")
    sp.add_argument("--note", default="")
    sp.add_argument("--file", default=os.path.join(HERE, "backup.json"))
    sp.add_argument("--force", action="store_true", help="overwrite an existing backup file")
    sp = sub.add_parser("restore", help="send the commands saved in a backup file")
    sp.add_argument("file", nargs="?", default=os.path.join(HERE, "backup.json"))

    args = p.parse_args()

    if args.cmd == "scan":
        for d in asyncio.run(scan(args.seconds)):
            print(json.dumps(d))
        return
    if args.cmd == "use":
        cfg = load_config()
        cfg["address"] = args.addr
        save_config(cfg)
        print("saved", args.addr)
        return
    if args.cmd == "backup":
        if os.path.exists(args.file) and not args.force:
            raise SystemExit(f"{args.file} already exists; pass --force or --file to keep both")
        data = build_backup(args)
        with open(args.file, "w") as f:
            json.dump(data, f, indent=2)
        print(json.dumps(data, indent=2))
        return
    if args.cmd == "info":
        print(json.dumps(asyncio.run(info(address_from(args), args.listen)), indent=2))
        return

    gap = 0.6
    if args.cmd in SIMPLE:
        commands = [SIMPLE[args.cmd]]
    elif args.cmd == "sync":
        commands = [sync_command()]
    elif args.cmd == "settime":
        commands = [sync_command(datetime.datetime.fromisoformat(args.when))]
    elif args.cmd == "color":
        commands = [color_command(args.r, args.g, args.b)]
    elif args.cmd == "raw":
        commands, gap = args.commands, args.gap
    elif args.cmd == "restore":
        with open(args.file) as f:
            backup = json.load(f)
        commands = expand(backup["restore_commands"])
    else:
        raise SystemExit("unknown command")
    asyncio.run(send(address_from(args), commands, args.listen, gap))


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # noqa: BLE001
        print(f"ERROR: {type(e).__name__}: {e}", file=sys.stderr)
        sys.exit(1)
