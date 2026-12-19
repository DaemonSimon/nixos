# scripts/limiter-bot.py
# Discord bot for the anti-spike limiter (modules/home/limiter-bot.nix).
#
#   /limit von bis both fields suggest times to pick ("jetzt", next half hours,
#                  "bis" with duration) or take digits: 19, 1930, 730, 19:30.
#                  Anything else is rejected. The limiter is forced on then.
#   /reaktivieren  turns the limiter back on if it was overridden in the
#                  current window.
#
# Only BROTHER_ID and OWNER_ID may use the commands. While a window is active
# the bot keeps the limiter on (re-enables it if it goes off) unless simon
# overrides it from the bar (limiter-override); then the brother gets a DM.
#
# Files (bot is the only writer of schedule.json and lock):
#   ~/.local/state/limiter-bot/schedule.json  planned windows
#   ~/.local/state/limiter-bot/lock           present while locked: "HH:MM-HH:MM\n<id>\n<end epoch>"
#   ~/.local/state/limiter-bot/override       written by limiter-override: "<id>"
#   ~/.local/share/spike-tracker/limiter-events.csv  what happened, for the spike report

import asyncio
import json
import os
import re
import subprocess
import time
import uuid
from datetime import datetime, timedelta

import discord
from discord import app_commands

TOKEN = os.environ["DISCORD_TOKEN"]
BROTHER = int(os.environ["BROTHER_ID"])
OWNER = int(os.environ["OWNER_ID"])
SYSTEMCTL = os.environ.get("SYSTEMCTL", "systemctl")
UNIT = "traffic-shaping"
MAX_HOURS = 12
BROTHER_NAME = os.environ.get("BROTHER_NAME", "Dein Bruder")  # shown in desktop notifications
NOTIFY_SEND = os.environ.get("NOTIFY_SEND", "notify-send")

STATE = os.path.expanduser("~/.local/state/limiter-bot")
SCHEDULE = os.path.join(STATE, "schedule.json")
LOCK = os.path.join(STATE, "lock")
OVERRIDE = os.path.join(STATE, "override")
EVENTS = os.path.expanduser("~/.local/share/spike-tracker/limiter-events.csv")

TIME = re.compile(r"^([0-9]{1,2}):?([0-9]{2})?$")  # 19 / 1930 / 730 / 19:30
DAYS = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]


# ---------- state ----------

def load():
    try:
        with open(SCHEDULE) as f:
            return json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return []


def save(windows):
    tmp = SCHEDULE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(windows, f, indent=1)
    os.replace(tmp, SCHEDULE)


def who(uid):
    """(name, verb) for notifications: ("Leif", "hat") or ("Du", "hast")."""
    return ("Du", "hast") if uid == OWNER else (BROTHER_NAME, "hat")


def notify(summary, body=""):
    """Short desktop notification (shown by the quickshell notification popup)."""
    try:
        subprocess.run([NOTIFY_SEND, "-a", "Ping-Limit", "-t", "6000", summary, body], timeout=5)
    except (OSError, subprocess.TimeoutExpired) as e:
        print(f"notify failed: {e!r}", flush=True)


def log_event(event, detail=""):
    new = not os.path.exists(EVENTS)
    os.makedirs(os.path.dirname(EVENTS), exist_ok=True)
    with open(EVENTS, "a") as f:
        if new:
            f.write("time,event,detail\n")
        f.write(f"{datetime.now():%Y-%m-%dT%H:%M:%S},{event},{detail}\n")


def label(w):
    s, e = datetime.fromtimestamp(w["start"]), datetime.fromtimestamp(w["end"])
    return f"{s:%H:%M}-{e:%H:%M}"


def long_label(w):
    s, e = datetime.fromtimestamp(w["start"]), datetime.fromtimestamp(w["end"])
    return f"{DAYS[s.weekday()]} {s:%d.%m.} von {s:%H:%M} bis {e:%H:%M}"


def shaping_active():
    return subprocess.run([SYSTEMCTL, "is-active", "--quiet", UNIT]).returncode == 0


def set_shaping(on):
    subprocess.run([SYSTEMCTL, "start" if on else "stop", UNIT])


def current(windows, now):
    for w in windows:
        if w["start"] <= now < w["end"]:
            return w
    return None


# ---------- discord ----------

intents = discord.Intents.none()
client = discord.Client(intents=intents)
tree = app_commands.CommandTree(client)


def allowed(inter):
    return inter.user.id in (BROTHER, OWNER)


async def dm_brother(text):
    try:
        user = await client.fetch_user(BROTHER)
        await user.send(text)
    except discord.HTTPException as e:
        print(f"DM failed: {e}", flush=True)


def parse_time(text, now):
    """'jetzt', '19', '1930', '730', '19:30' -> that time today; anything else -> None."""
    t = text.strip().lower()
    if t == "jetzt":
        return now.replace(second=0, microsecond=0)
    m = TIME.match(t)
    if not m:
        return None
    h, mi = int(m[1]), int(m[2] or 0)
    if h > 23 or mi > 59:
        return None
    return now.replace(hour=h, minute=mi, second=0, microsecond=0)


def duration(minutes):
    h, m = divmod(minutes, 60)
    if not h:
        return f"{m} Min"
    return f"{h} Std" + (f" {m} Min" if m else "")


def slots(after, count):
    """The next `count` half-hour marks after `after`."""
    t = after.replace(second=0, microsecond=0)
    t += timedelta(minutes=30 - t.minute % 30)
    return [t + timedelta(minutes=30 * i) for i in range(count)]


def matching(typed, now, ref):
    """Times for what is being typed: the parsed time and quarter hours starting with
    those digits, soonest after `ref` first (at 18:47, "2" gives 20:00 before 02:00)."""
    out = []
    p = parse_time(typed, now)
    if p:
        out.append(p)
    d = typed.strip().replace(":", "")
    if d.isdigit():
        for h in range(24):
            for mi in (0, 15, 30, 45):
                if f"{h:02d}{mi:02d}".startswith(d) or f"{h}{mi:02d}".startswith(d):
                    c = now.replace(hour=h, minute=mi, second=0, microsecond=0)
                    if c not in out:
                        out.append(c)
    out.sort(key=lambda t: (t - ref).total_seconds() % 86400)
    return out[:25]


async def von_complete(inter: discord.Interaction, current: str):
    now = datetime.now()
    if current.strip():
        return [app_commands.Choice(name=f"{t:%H:%M}", value=f"{t:%H:%M}") for t in matching(current, now, now)]
    return [app_commands.Choice(name="jetzt", value="jetzt")] + \
        [app_commands.Choice(name=f"{t:%H:%M}", value=f"{t:%H:%M}") for t in slots(now, 24)]


async def bis_complete(inter: discord.Interaction, current: str):
    now = datetime.now()
    start = parse_time(str(inter.namespace.von or ""), now) or now
    times = matching(current, now, start) if current.strip() else slots(start, 24)
    choices = []
    for t in times:
        mins = int((t - start).total_seconds() // 60)
        if mins <= 0:
            mins += 24 * 60  # past midnight
        choices.append(app_commands.Choice(name=f"{t:%H:%M} ({duration(mins)})", value=f"{t:%H:%M}"))
    return choices[:25]


@tree.command(name="limit", description="Limiter für einen Zeitraum einschalten")
@app_commands.describe(von="Start: auswählen, 'jetzt' oder Zahlen tippen (19, 1930, 19:30)",
                       bis="Ende: auswählen oder Zahlen tippen (20, 2030, 20:30)")
@app_commands.autocomplete(von=von_complete, bis=bis_complete)
@app_commands.allowed_installs(guilds=True, users=False)
@app_commands.allowed_contexts(guilds=True, dms=True, private_channels=False)
async def limit(inter: discord.Interaction, von: str, bis: str):
    if not allowed(inter):
        await inter.response.send_message("❌ Nicht erlaubt.", ephemeral=True)
        return
    now = datetime.now()
    start, end = parse_time(von, now), parse_time(bis, now)
    if not start or not end:
        await inter.response.send_message(
            "❌ Abgelehnt. Zeit auswählen oder nur Zahlen tippen, z.B. `19`, `1930` oder `19:30`.", ephemeral=True)
        return
    if end <= start:
        end += timedelta(days=1)  # e.g. 23:00-01:00
    if end <= now:
        start += timedelta(days=1)  # already over today -> tomorrow
        end += timedelta(days=1)
    if end - start > timedelta(hours=MAX_HOURS):
        await inter.response.send_message(f"❌ Abgelehnt. Höchstens {MAX_HOURS} Stunden am Stück.", ephemeral=True)
        return

    windows = load()
    s, e = start.timestamp(), end.timestamp()
    for w in windows:
        if s < w["end"] and w["start"] < e:
            await inter.response.send_message(
                f"❌ Abgelehnt. Überschneidet sich mit {long_label(w)}.", ephemeral=True)
            return
    w = {"id": uuid.uuid4().hex[:8], "start": s, "end": e, "by": inter.user.id,
         "seen": False, "was_on": False, "overridden": False}
    windows.append(w)
    windows.sort(key=lambda x: x["start"])
    save(windows)
    log_event("planned", label(w))
    name, verb = who(inter.user.id)
    notify(f"{name} {verb} den Limiter gebucht", long_label(w))
    await inter.response.send_message(f"✅ Limiter ist {long_label(w)} an.")
    await enforce()


@tree.command(name="reaktivieren", description="Limiter wieder einschalten, wenn er in deinem Zeitraum überschrieben wurde")
@app_commands.allowed_installs(guilds=True, users=False)
@app_commands.allowed_contexts(guilds=True, dms=True, private_channels=False)
async def reaktivieren(inter: discord.Interaction):
    if not allowed(inter):
        await inter.response.send_message("❌ Nicht erlaubt.", ephemeral=True)
        return
    windows = load()
    w = current(windows, time.time())
    if not w:
        await inter.response.send_message("ℹ️ Gerade ist kein Zeitraum aktiv. Neuen mit `/limit` anlegen.", ephemeral=True)
        return
    if not w["overridden"]:
        await inter.response.send_message(f"ℹ️ Limiter ist schon an ({label(w)}).", ephemeral=True)
        return
    w["overridden"] = False
    save(windows)
    await asyncio.to_thread(set_shaping, True)  # here, so enforce() doesn't log it as "re-enabled"
    log_event("reactivated", label(w))
    name, verb = who(inter.user.id)
    notify(f"{name} {verb} den Limiter wieder aktiviert", f"bis {datetime.fromtimestamp(w['end']):%H:%M}")
    await inter.response.send_message(f"✅ Limiter ist wieder an, bis {datetime.fromtimestamp(w['end']):%H:%M}.")
    await enforce()


# ---------- enforcement ----------

enforce_lock = asyncio.Lock()


async def enforce():
    async with enforce_lock:
        now = time.time()
        windows = load()
        changed = False
        cur = current(windows, now)

        # simon overrode the current window from the bar
        try:
            with open(OVERRIDE) as f:
                ov = f.read().strip()
            os.remove(OVERRIDE)
        except FileNotFoundError:
            ov = ""
        if ov and cur and ov == cur["id"] and not cur["overridden"]:
            cur["overridden"] = True
            changed = True
            log_event("overridden", label(cur))
            await dm_brother(f"⚠️ Der Limiter wurde um {datetime.now():%H:%M} ausgeschaltet "
                             f"(dein Zeitraum {label(cur)}). Mit `/reaktivieren` wieder einschalten.")

        if cur and not cur["overridden"]:
            on = await asyncio.to_thread(shaping_active)
            first = not cur["seen"]
            if first:
                cur["seen"], cur["was_on"] = True, on
                changed = True
                log_event("start", label(cur))
                name, verb = who(cur["by"])
                notify(f"{name} {verb} den Limiter aktiviert", f"bis {datetime.fromtimestamp(cur['end']):%H:%M}")
            if not on:
                await asyncio.to_thread(set_shaping, True)
                if not first:
                    log_event("re-enabled", label(cur))  # went off without the override popup

        # finished windows: switch off again, unless it was on before the window began
        for w in [w for w in windows if w["end"] <= now]:
            if w["seen"] and not w["was_on"] and not w["overridden"] and not current(windows, now):
                await asyncio.to_thread(set_shaping, False)
            log_event("end", label(w))
            name, _ = who(w["by"])
            notify(f"Limiter-Zeit {'von ' + name + ' ' if name != 'Du' else ''}ist vorbei", label(w))
            windows.remove(w)
            changed = True

        if changed:
            save(windows)

        if cur and not cur["overridden"]:
            tmp = LOCK + ".tmp"
            with open(tmp, "w") as f:
                f.write(f"{label(cur)}\n{cur['id']}\n{int(cur['end'])}\n")
            os.replace(tmp, LOCK)
        elif os.path.exists(LOCK):
            os.remove(LOCK)


async def loop():
    while True:
        try:
            await enforce()
        except Exception as e:  # keep the loop alive, the service log shows what failed
            print(f"enforce failed: {e!r}", flush=True)
        await asyncio.sleep(5)


@client.event
async def setup_hook():
    os.makedirs(STATE, exist_ok=True)
    await tree.sync()
    client.loop.create_task(loop())


@client.event
async def on_ready():
    print(f"logged in as {client.user}", flush=True)


client.run(TOKEN, log_handler=None)
