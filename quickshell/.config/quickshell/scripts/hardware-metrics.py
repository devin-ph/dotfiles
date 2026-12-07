#!/usr/bin/python3
"""Read-only hardware and system telemetry for the UI host (Metrics.qml, SystemInfo.qml).

The GPU reading follows whichever GPU is doing the work: an NVIDIA GPU while it is
awake and in use (or the only one with a driver), otherwise the AMD or Intel one.
The `about` mode lists every display device from udev's PCI database, so a sleeping
dGPU is never woken.
"""
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import time

HWMON = Path("/sys/class/hwmon")
# The CPU package sensor, by hwmon driver and label: AMD (k10temp, zenpower), Intel (coretemp).
CPU_SENSORS = (("k10temp", "Tctl"), ("zenpower", "Tdie"), ("coretemp", "Package id 0"))
PCI = Path("/sys/bus/pci/devices")
UDEV = Path("/run/udev/data")
DMI = Path("/sys/devices/virtual/dmi/id")
DMI_PLACEHOLDERS = {
    "", "system product name", "to be filled by o.e.m.", "default string",
    "not specified", "none", "o.e.m.", "unknown",
}
PCI_VENDORS = {"0x1002": "AMD", "0x10de": "NVIDIA", "0x8086": "Intel"}
NVIDIA_SMI = "/usr/bin/nvidia-smi"
ACPI = Path("/sys/class/thermal/thermal_zone0")
ACPI_UI_C = 85  # Former acpitz display threshold, not a Tctl or hardware limit.
INTERVAL = 2


def read(path):
    try:
        return path.read_text().strip()
    except (OSError, UnicodeError):
        return None


def integer(path):
    value = read(path)
    if value is None or not re.fullmatch(r"-?[0-9]{1,19}", value):
        return None
    number = int(value)
    return number if -(1 << 63) <= number < (1 << 63) else None


def cpu_temperature():
    """(label, millidegrees) of the first CPU package sensor found, or (None, None)."""
    try:
        chips = {read(p / "name"): p for p in sorted(HWMON.iterdir())}
    except OSError:
        return None, None
    for name, label in CPU_SENSORS:
        chip = chips.get(name)
        if chip is None:
            continue
        for sensor in sorted(chip.glob("temp*_input")):
            if read(sensor.with_name(sensor.name.replace("_input", "_label"))) == label:
                value = integer(sensor)
                if value is not None and value >= -273150:
                    return label, value
    return None, None


def model_name(device, vendor):
    """The device's name from udev's hardware database, its bracketed marketing name if it has
    one (Rembrandt [Radeon 680M] -> AMD Radeon 680M), prefixed with the vendor."""
    data = read(UDEV / f"+pci:{device.name}") or ""
    m = re.search(r"^E:ID_MODEL_FROM_DATABASE=(.+)$", data, re.M)
    if not m:
        return f"{vendor} Graphics".strip()
    bracketed = re.search(r"\[([^\]]+)\]", m[1])
    name = (bracketed[1] if bracketed else m[1]).strip()
    if not vendor or name.lower().startswith(vendor.lower()):
        return name
    return f"{vendor} {name}"


def hwmon(device, name):
    try:
        matches = [p for p in (device / "hwmon").iterdir()
                   if read(p / "name") == name]
    except OSError:
        return None
    return matches[0] if len(matches) == 1 else None


def temperature(h, label):
    if h is None or read(h / "temp1_label") != label:
        return None
    value = integer(h / "temp1_input")
    return value if value is not None and value >= -273150 else None


def degrees(value):
    return f"{value / 1000:.1f}°C" if value is not None else "n/a"


def cpu_times():
    fields = (read(Path("/proc/stat")) or "").splitlines()
    fields = fields[0].split() if fields else []
    if len(fields) < 9 or fields[0] != "cpu":
        return None
    if not all(re.fullmatch(r"[0-9]{1,20}", v) for v in fields[1:9]):
        return None
    # guest and guest_nice are already included in user and nice.
    ticks = [int(v) for v in fields[1:9]]
    if any(v >= (1 << 64) for v in ticks):
        return None
    return tuple(ticks)


def usage(previous, current):
    if previous is None or current is None or len(previous) != 8 or len(current) != 8:
        return None
    deltas = [b - a for a, b in zip(previous, current)]
    if any(delta < 0 for delta in deltas):
        return None
    total, idle = sum(deltas), deltas[3] + deltas[4]
    if total <= 0:
        return None
    return 100 * (total - idle) // total


def cpu_name():
    """The processor's model without trademarks, "CPU", the clock or the core count
    (AMD Ryzen 7 7735HS with Radeon Graphics -> AMD Ryzen 7 7735HS)."""
    m = re.search(r"^model name\s*:\s*(.+)$", read(Path("/proc/cpuinfo")) or "", re.M)
    if not m:
        return "Processor"
    name = " ".join(re.sub(r"\((R|TM)\)|\bCPU\b", " ", m[1]).split())
    name = re.sub(r" (@ .+|with .+ Graphics|\d+-Core Processor|Processor)$", "", name)
    return name or "Processor"


def frequency():
    data = read(Path("/proc/cpuinfo")) or ""
    try:
        mhz = [float(line.partition(":")[2])
               for line in data.splitlines()
               if line.partition(":")[0].strip() == "cpu MHz"]
        if mhz and all(math.isfinite(v) and v >= 0 for v in mhz):
            ghz = sum(mhz) / len(mhz) / 1000
            return ghz if math.isfinite(ghz) else None
    except ValueError:
        pass
    return None


def cpu_record(name, previous, current):
    percent = usage(previous, current)
    text = f"{percent}%" if percent is not None else "n/a"
    label, temp = cpu_temperature()
    ghz = frequency()
    clock = f"{ghz:.2f} GHz" if ghz is not None else "n/a"
    acpi = integer(ACPI / "temp") if read(ACPI / "type") == "acpitz" else None
    if acpi is not None and acpi < -273150:
        acpi = None
    # Preserve the native temperature module's positive-Celsius rounding.
    rounded = (acpi + 500) // 1000 if acpi is not None else None
    critical = rounded is not None and rounded >= ACPI_UI_C
    tooltip = (f"{name}\nUsage: {text}\nTemperature ({label or 'package'}): {degrees(temp)}"
               f"\nAverage Frequency: {clock}")
    if critical:
        text += f" ACPI {rounded}°!"
        tooltip += f"\nACPI UI warning: {degrees(acpi)} (85°C rounded threshold)"
    elif acpi is None:
        tooltip += "\nACPI UI warning sensor: n/a"
    return {"text": text, "tooltip": tooltip,
            "class": "critical" if critical else "normal"}


def graphics_devices():
    """Display-class PCI devices as (path, bound driver name or None)."""
    found = []
    try:
        devices = sorted(PCI.iterdir())
    except OSError:
        return found
    for device in devices:
        if not (read(device / "class") or "").startswith("0x03"):
            continue
        try:
            driver = (device / "driver").resolve(strict=True).name
        except (OSError, RuntimeError):
            driver = None  # e.g. the iGPU while amdgpu is blacklisted
        found.append((device, driver))
    return found


def held_open():
    """Whether a readable process holds an NVIDIA device node (sysfs/procfs only, never wakes)."""
    for fds in Path("/proc").glob("[0-9]*/fd"):
        try:
            for fd in fds.iterdir():
                if re.fullmatch(r"/dev/nvidia[0-9]+", os.readlink(fd)):
                    return True
        except OSError:
            continue
    return False


def unavailable(name):
    return {"text": "n/a", "tooltip": f"{name}\nUtilization: n/a"}


def amd_record(gpu):
    name = model_name(gpu, "AMD")
    if read(gpu / "vendor") != "0x1002":
        return unavailable(name)
    percent = integer(gpu / "gpu_busy_percent")
    text = f"{percent}%" if percent is not None and 0 <= percent <= 100 else "n/a"
    h = hwmon(gpu, "amdgpu")
    temp = temperature(h, "edge")
    hz = integer(h / "freq1_input") if h and read(h / "freq1_label") == "sclk" else None
    clock = f"{hz / 1000000:g} MHz" if hz is not None and hz >= 0 else "n/a"
    power = integer(h / "power1_input") if h and read(h / "power1_label") == "PPT" else None
    watts = f"{power / 1000000:.1f} W" if power is not None and power >= 0 else "n/a"
    used = integer(gpu / "mem_info_vram_used")
    total = integer(gpu / "mem_info_vram_total")
    vram = (f"{used // 1048576} / {total // 1048576} MiB"
            if used is not None and total is not None and 0 <= used <= total else "n/a")
    return {"text": text,
            "tooltip": f"{name}\nUtilization: {text}"
                       f"\nTemperature: {degrees(temp)}\nGraphics Clock: {clock}"
                       f"\nAPU Power (PPT): {watts}\nVRAM: {vram}"}


def intel_record(gpu):
    # i915 and xe expose no busy share in sysfs, so only the name is known.
    return unavailable(model_name(gpu, "Intel"))


def nvidia_record(gpu):
    """Query an already-awake NVIDIA dGPU; None when nvidia-smi gives nothing usable."""
    try:
        out = subprocess.run(
            [NVIDIA_SMI, f"--id={gpu.name}",
             "--query-gpu=name,utilization.gpu,temperature.gpu,power.draw,memory.used,memory.total",
             "--format=csv,noheader,nounits"],
            capture_output=True, text=True, timeout=2, env={"LC_ALL": "C"})
    except (OSError, subprocess.SubprocessError):
        return None
    fields = [f.strip() for f in out.stdout.strip().split(",")]
    if out.returncode != 0 or len(fields) != 6 or not fields[0]:
        return None

    def number(value):
        try:
            result = float(value)
        except ValueError:
            return None
        return result if math.isfinite(result) and result >= 0 else None

    name = fields[0] if fields[0].startswith("NVIDIA") else f"NVIDIA {fields[0]}"
    percent, temp, power, used, total = map(number, fields[1:])
    text = f"{percent:.0f}%" if percent is not None and percent <= 100 else "n/a"
    heat = f"{temp:.1f}°C" if temp is not None else "n/a"
    watts = f"{power:.1f} W" if power is not None else "n/a"
    vram = (f"{used:.0f} / {total:.0f} MiB"
            if used is not None and total is not None and used <= total else "n/a")
    return {"text": text,
            "tooltip": f"{name}\nUtilization: {text}\nTemperature: {heat}"
                       f"\nPower: {watts}\nVRAM: {vram}"}


def gpu_record():
    """The NVIDIA GPU while it is doing the work, otherwise the AMD or Intel one."""
    devices = graphics_devices()
    other = next(((d, driver) for d, driver in devices if driver in ("amdgpu", "i915", "xe")), None)
    dgpu = next((d for d, driver in devices if driver == "nvidia"), None)
    # nvidia-smi wakes a sleeping dGPU and polling keeps an idle one awake, so it only runs
    # when the GPU is already up (or has no runtime power management, as on most desktops)
    # and either the sole usable GPU or in use.
    if (dgpu is not None and read(dgpu / "power/runtime_status") in ("active", "unsupported")
            and (other is None or held_open())):
        record = nvidia_record(dgpu)
        if record is not None:
            return record
    if other is not None:
        device, driver = other
        return amd_record(device) if driver == "amdgpu" else intel_record(device)
    return unavailable("Graphics (dGPU asleep)" if dgpu is not None else "Graphics")


def device_model():
    for field in ("product_name", "board_name"):
        value = read(DMI / field) or ""
        if value.lower() not in DMI_PLACEHOLDERS:
            return value
    return ""


def all_gpus():
    """Every display device from sysfs/udev, boot_vga first; never wakes a sleeping dGPU."""
    devices = sorted(
        graphics_devices(),
        key=lambda item: (0 if read(item[0] / "boot_vga") == "1" else 1, item[0].name),
    )
    names = []
    for device, _ in devices:
        vendor = PCI_VENDORS.get(read(device / "vendor") or "", "")
        name = model_name(device, vendor)
        if name and name not in names:
            names.append(name)
    return names


def memory_total():
    m = re.search(r"^MemTotal:\s+(\d+)\s+kB$", read(Path("/proc/meminfo")) or "", re.M)
    return f"{int(m[1]) / 1048576:.1f} GiB" if m else ""


def root_disk():
    try:
        st = os.statvfs("/")
    except OSError:
        return ""
    total = st.f_blocks * st.f_frsize
    used = (st.f_blocks - st.f_bfree) * st.f_frsize
    if total <= 0 or used < 0 or used > total:
        return ""
    return f"{used / 1073741824:.1f} of {total / 1073741824:.1f} GiB"


def os_name():
    values = {}
    for line in (read(Path("/etc/os-release")) or "").splitlines():
        key, sep, value = line.partition("=")
        if sep and key in ("PRETTY_NAME", "NAME"):
            values[key] = value.strip().strip('"').strip("'")
    return values.get("PRETTY_NAME") or values.get("NAME") or ""


def hyprland_version():
    try:
        out = subprocess.run(["/usr/bin/hyprctl", "version", "-j"],
                             capture_output=True, text=True, timeout=2)
        if out.returncode == 0 and out.stdout.strip():
            data = json.loads(out.stdout)
            version = str(data.get("version") or data.get("tag") or "").strip().lstrip("v")
            if version:
                return version
    except (OSError, subprocess.SubprocessError, ValueError):
        pass
    try:
        out = subprocess.run(["/usr/bin/Hyprland", "--version"],
                             capture_output=True, text=True, timeout=2)
        m = re.search(r"^Hyprland\s+(\S+)", out.stdout or "", re.M)
        if m:
            return m[1].lstrip("v")
    except (OSError, subprocess.SubprocessError):
        pass
    return ""


def about_record():
    return {
        "device": device_model(),
        "cpu": cpu_name(),
        "gpus": all_gpus(),
        "memory": memory_total(),
        "disk": root_disk(),
        "os": os_name(),
        "kernel": read(Path("/proc/sys/kernel/osrelease")) or "",
        "hyprland": hyprland_version(),
    }


def emit(record):
    print(json.dumps(record, ensure_ascii=False), flush=True)


def main():
    if sys.argv[1:] == ["gpu"]:
        emit(gpu_record())
    elif sys.argv[1:] == ["about"]:
        emit(about_record())
    elif sys.argv[1:] == ["cpu"]:
        name = cpu_name()
        previous = cpu_times()
        time.sleep(0.1)  # Match native CPU's initial sampling window.
        while True:
            started = time.monotonic()
            current = cpu_times()
            emit(cpu_record(name, previous, current))
            previous = current
            time.sleep(max(0, INTERVAL - (time.monotonic() - started)))
    else:
        raise SystemExit("Expected cpu, gpu or about")


if __name__ == "__main__":
    try:
        main()
    except BrokenPipeError:
        pass
