# TODO — Frontend Analytics SPA

Goal: build a static Single Page App (SPA) in `apps/frontend` that accepts a `Network` contract address and provides analytics views for sensors and readings.

## Core requirements

- [ ] Reading Counts — per-sensor total readings, reads per selected time window (1h / 24h / 7d / custom), global totals and filters.
- [ ] Latest / Staleness — show each sensor's latest reading timestamp, staleness badges, staleness distribution and ability to list stale sensors.
- [ ] Validation Rate — compute percent of readings validated vs submitted (per-sensor and per-validator), include trend sparkline and sortable table.
- [ ] Signature / Relayer Checks — show fraction of readings submitted by device vs relayer, highlight abnormal relayer activity.
- [ ] Out-of-Range Detection — allow per-sensor expected ranges, flag and list readings outside range with counts and recent examples.
- [ ] Device Uptime & Availability — estimate uptime based on expected reporting cadence, show availability % and a timeline for each sensor.
- [ ] Submission Latency — measure and visualize latency between reading timestamp and on-chain transaction time; show histograms and per-sensor averages.
- [ ] Per-Customer Usage — aggregate usage/consumption per customer or owner (group sensors by owner), support sum/avg over configurable windows.
- [ ] Trend Analysis — time-series charts (rolling average, moving median) per sensor, configurable windows and anomaly markers.
- [ ] Top-N Lists — Top/Bottom lists for highest/lowest readings, most validations, most relays, most stale sensors; provide drilldown links.

## Platform & build requirements

- The SPA must be static-buildable (`pnpm build`) and deployable to static hosting (Vercel / Netlify / GitHub Pages).
- When the user first entered the website, UI must accept a `JsonRpcProvider` url and the target `Network` contract address (text input or as query param) and use it to load sensors and events.

## Suggested acceptance criteria

- The app builds successfully to static assets with `pnpm build` in `apps/frontend`.
- Given a valid `Network` address, the app retrieves sensor addresses and displays Reading Counts and Latest/Staleness views.
- Each view should support a time-window selector and basic sorting/filtering.

## Implementation notes (non-prescriptive)

- Use `ethers.js` for on-chain reads and event indexing in the browser (or a lightweight backend/indexer if history is large).
- Use React + Vite for SPA, charting libraries like Recharts / Chart.js / ApexCharts for time-series visualization.
- Pre-aggregate or paginate events if the network history is large — consider asking users for a `FROM_BLOCK` to limit indexing.
