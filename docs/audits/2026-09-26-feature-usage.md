# Native feature usage — 26 September 2026

## Scope

Read-only live SQL review of PostHog project 568935. Queries cover the rolling
14 days ending at the review on 26 September UTC, with event filters
`environment = production`, `is_simulator = false`, and `$is_testflight = false`.
Users are distinct PostHog `person_id` values. No live configuration changed.
This excludes events without the required properties; it does not exclude an
owner or internal tester using an App Store build. Instrumentation coverage
varies by released build. These are observed counts, not audited retention KPIs.

## Feature reach and activity

| Activity | Unique users | Events |
| --- | ---: | ---: |
| App ready | 151 | 374 |
| Any scan started | 69 | 662 |
| Single scan started | 59 | 421 |
| Bulk scan started | 34 | 241 |
| Any scan completed | 45 | 419 |
| Single matched result | 39 | 172 |
| Single candidate review | 24 | 69 |
| Single pricing retry | 4 | 4 |
| Bulk results ready | 10 | 174 |
| Locked bulk preview completed | 23 | 45 |
| Single item added to collection | 21 | 157 |
| Bulk save to collection | 4 | 95 |
| Collection item opened | 10 | 55 |
| Chart timeframe changed | 13 | 78 |
| Collection search toggled | 6 | 12 |
| Referral opened | 40 | 50 |

Rows overlap. Bulk save events count save actions, not figures saved. Scan
completion also includes candidate-review and pricing-retry outcomes, so it
must not be equated with successful recognition or divided by starts to claim
an attempt success rate. Locked previews are separate from usable bulk results.

## Repeat usage

- 31 of 151 app-ready users appeared on more than one UTC date (20.5%). This
  is repeat activity within the window, not D1/D7 cohort retention.
- 53 of 69 scan users started more than one scan. Only 13 scanned on multiple
  UTC dates (18.8%). Median scan starts per scanner: 3; maximum: 106.
- 10 of 45 result users reached scan completion on multiple dates. Median
  completion events: 2; maximum: 93. One person accounts for 22.2% of all
  completion events, so averages exaggerate typical use.
- 7 of 21 single-save users saved on multiple dates. All 4 bulk-save users
  saved on multiple dates; one accounts for 55 of 95 bulk-save events.

## Interpretation

Single scanning is the most widely used measured core feature. Bulk attracts
substantial initial interest but usable results and saving are concentrated
in a small group. Collection and chart interactions reach fewer people.
Most observed app activity occurs on only one date in this window.

Prioritize successful scan recovery and the first collection save. Before
changing bulk access or pricing, compare attempt outcomes by access cohort:
preview locks, purchase gates, recognition failures, abandonment, and successful
bulk results have different causes. A scan-start-to-save cohort funnel and
build-filtered D1/D7 return rates are the next decision reports.

Source: [PostHog SQL editor](https://us.posthog.com/project/568935/sql), checked
against native `ScanStore.swift` and `BulkScanResultsView.swift` event semantics.
