# Native Paywall

Date: 2026-12-24

## Decision

The app opens its own SwiftUI paywall (`Features/Paywall/`) instead of the
Superwall web paywall. The approved design is an example collector card that
shows a market value and a last-sold date. Its tilt, foil and count-up are
native animation.

The PostHog flag `superwall_paywall` is the way back. When it is on and Superwall
is configured, every upgrade entry point uses the Superwall placements again,
without a release. The flag has not been created, so the native paywall is the
default.

## Rules

- Prices, currency and trial length come from RevenueCat's current offering.
  The saving is calculated from those two prices and rounded down.
- A free trial is offered only when Apple reports that this customer can still
  have it. Someone who has had it reads "7-day trial used", because offering
  another would charge them by surprise. If Apple can't say, nothing is shown.
- Each plan states its trial, and the monthly plan says "No free trial". The line
  under the button says when the first payment is taken.
- The amount billed is the largest text in each plan. Close and Restore are
  always visible.
- Anyone without Pro who reaches the access screen sees the paywall without
  signing in first. It opens once per visit and can be closed.
- If prices cannot load, the paywall says so and offers Try again.
- The card's price and date are fixed samples and stay labelled "Example".

## Consequences

- Changing the paywall now needs an app release.
- Superwall experiments and reporting do not cover people who see the native
  paywall. PostHog `paywall_presented` and `paywall_dismissed` carry
  `paywall: collector_slab`.
