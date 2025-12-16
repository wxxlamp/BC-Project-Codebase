#!/usr/bin/env python
# -*- coding: utf-8 -*-

"""
Local EduNFT log analytics (no blockchain / Web3).

Input:
    - A local text log file, e.g. mock_log.txt
      Each line looks like:
      [INFO] Event: submitted | eventTime=2025-01-12T10:21:05Z | block=1199801 | tx=0x... | ...

Output:
    1) A full event timeline CSV (sorted by eventTime).
    2) A line chart of event counts over time (PNG).
    3) Simple leaderboards:
        - Top authors by number of submissions.
        - Top sellers by total sold volume (sum of price in 'bought').
"""

import csv
import argparse
from pathlib import Path
from datetime import datetime
from collections import defaultdict

import matplotlib.pyplot as plt


# ==============================
# 1. Log parsing
# ==============================

def parse_log_line(line: str):
    """
    Parse a single log line of the form:

    [INFO] Event: submitted | eventTime=2025-01-12T10:21:05Z | block=... | tx=... | ...

    Returns:
        dict with at least keys: eventName, eventTime
        or None if the line does not contain an event.
    """
    if "Event:" not in line or "eventTime=" not in line:
        return None

    parts = line.strip().split("|")
    data = {}

    # First part: [INFO] Event: <name>
    first = parts[0]
    # e.g. "[INFO] Event: submitted"
    if "Event:" in first:
        # Take the substring after "Event:"
        name_part = first.split("Event:")[1].strip()
        # Some lines might have extra spaces, so normalize to single word
        event_name = name_part.split()[0]
        data["eventName"] = event_name

    # The remaining parts should be key=value pairs
    for p in parts[1:]:
        p = p.strip()
        if "=" in p:
            key, value = p.split("=", 1)
            key = key.strip()
            value = value.strip()
            data[key] = value

    # Require eventTime to exist
    if "eventTime" not in data:
        return None

    return data


def load_events_from_log(path: Path):
    """
    Read a log file and parse all event lines into a list of dicts.
    Each dict has at least: eventName, eventTime, etc.
    """
    events = []
    with path.open("r", encoding="utf-8") as f:
        for line in f:
            ev = parse_log_line(line)
            if ev:
                events.append(ev)
    return events


def parse_iso_time(ts: str) -> datetime:
    """
    Parse ISO8601 timestamp like '2025-01-12T10:21:05Z' into a datetime.
    """
    # Replace trailing 'Z' with '+00:00' for fromisoformat
    if ts.endswith("Z"):
        ts = ts[:-1] + "+00:00"
    return datetime.fromisoformat(ts)


# ==============================
# 2. Timeline CSV
# ==============================

def write_timeline_csv(events, csv_path: Path):
    """
    Write all events into a single CSV file, sorted by eventTime.
    """

    # Sort by eventTime as datetime
    events_sorted = sorted(events, key=lambda e: parse_iso_time(e["eventTime"]))

    # Collect all keys as CSV headers
    headers = set()
    for ev in events_sorted:
        headers.update(ev.keys())
    headers = list(headers)

    csv_path.parent.mkdir(parents=True, exist_ok=True)
    with csv_path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=headers)
        writer.writeheader()
        for ev in events_sorted:
            writer.writerow(ev)

    print(f"[INFO] Wrote full event timeline CSV: {csv_path} (total {len(events_sorted)} events)")


# ==============================
# 3. Line chart (events over time)
# ==============================

def plot_events_over_time(events, png_path: Path):
    """
    Make a simple line chart:
    - X axis: time
    - Y axis: cumulative event count per event type
    """

    if not events:
        print("[WARN] No events to plot.")
        return

    # Sort by time
    events_sorted = sorted(events, key=lambda e: parse_iso_time(e["eventTime"]))

    # Unique time points in order
    time_points = []
    # Global cumulative counts per eventName
    event_types = set(ev["eventName"] for ev in events_sorted)
    cumulative_counts = {name: 0 for name in event_types}
    # For plotting: for each event type, store series of y-values
    series = {name: [] for name in event_types}

    last_time = None
    for ev in events_sorted:
        t = parse_iso_time(ev["eventTime"])
        # If time changes, record the new time point
        if last_time is None or t != last_time:
            time_points.append(t)
            last_time = t
        # Increase count for this event type
        name = ev["eventName"]
        cumulative_counts[name] += 1
        # For other event types, keep the last value; we will handle that later
        # Here we only update this event type; we will normalize lengths afterward
        for n in event_types:
            # We append per time point only once, so we delay this:
            # Instead, we'll build snapshots below.
            pass

    # Rebuild cumulative series properly (per time point):
    cumulative_counts = {name: 0 for name in event_types}
    # Initialize empty series again
    series = {name: [] for name in event_types}

    idx = 0
    last_t = None
    # To avoid O(N^2), create a mapping from time->events
    events_by_time = defaultdict(list)
    for ev in events_sorted:
        events_by_time[parse_iso_time(ev["eventTime"])].append(ev)

    for t in time_points:
        # Update counts for all events at this time
        for ev in events_by_time[t]:
            cumulative_counts[ev["eventName"]] += 1
        # Record snapshot for each event type
        for name in event_types:
            series[name].append(cumulative_counts[name])
        last_t = t
        idx += 1

    # Plot
    plt.figure(figsize=(10, 6))
    for name in sorted(event_types):
        plt.plot(time_points, series[name], label=name)

    plt.xlabel("Time")
    plt.ylabel("Cumulative event count")
    plt.title("EduNFT events over time (by event type)")
    plt.legend()
    plt.tight_layout()

    png_path.parent.mkdir(parents=True, exist_ok=True)
    plt.savefig(png_path)
    plt.close()
    print(f"[INFO] Saved line chart to: {png_path}")


# ==============================
# 4. Leaderboards
# ==============================

def compute_leaderboards(events, prefix: Path):
    """
    Compute and export simple leaderboards:
        - Top authors by number of submitted events.
        - Top sellers by total sold volume in bought events.
    """

    # Top authors by submissions
    author_counts = defaultdict(int)
    for ev in events:
        if ev["eventName"] == "submitted" and "author" in ev:
            author_counts[ev["author"]] += 1

    authors_sorted = sorted(
        author_counts.items(), key=lambda x: x[1], reverse=True
    )

    authors_csv = prefix.with_name(prefix.name + "_authors.csv")
    with authors_csv.open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["author", "submission_count"])
        for addr, count in authors_sorted:
            writer.writerow([addr, count])

    print(f"[INFO] Wrote author leaderboard to: {authors_csv}")

    # Top sellers by total sold volume
    seller_volume = defaultdict(int)
    for ev in events:
        if ev["eventName"] == "bought":
            seller = ev.get("seller")
            price_str = ev.get("price")
            if seller and price_str is not None:
                try:
                    price = int(price_str)
                except ValueError:
                    price = 0
                seller_volume[seller] += price

    sellers_sorted = sorted(
        seller_volume.items(), key=lambda x: x[1], reverse=True
    )

    sellers_csv = prefix.with_name(prefix.name + "_sellers.csv")
    with sellers_csv.open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["seller", "total_sold_wei"])
        for addr, vol in sellers_sorted:
            writer.writerow([addr, vol])

    print(f"[INFO] Wrote seller leaderboard to: {sellers_csv}")


# ==============================
# 5. CLI
# ==============================

def parse_args():
    parser = argparse.ArgumentParser(
        description="Local EduNFT log analytics (timeline, chart, leaderboards)"
    )
    parser.add_argument(
        "--log",
        type=str,
        default="log.txt",
        help="Path to local log file (default: log.txt)",
    )
    parser.add_argument(
        "--timeline-csv",
        type=str,
        default="all_events_timeline.csv",
        help="Output CSV for full event timeline (default: all_events_timeline.csv)",
    )
    parser.add_argument(
        "--chart",
        type=str,
        default="events_over_time.png",
        help="Output PNG path for line chart (default: events_over_time.png)",
    )
    parser.add_argument(
        "--leaderboard-prefix",
        type=str,
        default="leaderboard",
        help="Prefix for leaderboard CSV files (default: leaderboard)",
    )
    return parser.parse_args()


def main():
    args = parse_args()

    log_path = Path(args.log)
    if not log_path.exists():
        raise SystemExit(f"[ERROR] Log file not found: {log_path}")

    events = load_events_from_log(log_path)
    if not events:
        raise SystemExit("[ERROR] No events parsed from log file.")

    # 1) Full timeline CSV
    timeline_path = Path(args.timeline_csv)
    write_timeline_csv(events, timeline_path)

    # 2) Line chart
    chart_path = Path(args.chart)
    plot_events_over_time(events, chart_path)

    # 3) Leaderboards
    leaderboard_prefix = Path(args.leaderboard_prefix)
    compute_leaderboards(events, leaderboard_prefix)


if __name__ == "__main__":
    main()
