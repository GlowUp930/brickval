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
- The paywall has its own window above the app. In 1.17 (204) it opened inside the
  app's window, so a sign-in sheet that was still closing held it back. The app
  recorded a failure, the paywall appeared anyway, and nothing could close it.
- The card's price and date are fixed samples and stay labelled "Example".

## The gift after a cancelled payment

Added 2026-12-31. When someone closes Apple's payment sheet, a brick gift box
(`GiftView.swift`) opens over the paywall and offers a cheaper yearly plan.

- It appears once per install, and only after a cancelled payment. Closing the
  paywall never triggers it. Close is visible from the start and there is no
  countdown: Apple removed another app in April 2026 partly over an offer shown
  after people declined.
- The plan is the yearly package of the RevenueCat offering `gift`. Without that
  offering, or if the plan isn't cheaper than the normal yearly one, no gift
  shows. This is also how to switch it off without a release.
- The crossed-out price is twelve payments on the monthly plan, and the
  percentage is measured against it. Both come from the store's prices.
- The product must be in the same App Store subscription group as the others, or
  people could hold two subscriptions and get a second trial.

## Consequences

- Changing the paywall now needs an app release.
- Superwall experiments and reporting do not cover people who see the native
  paywall. Keep its campaign running while people use 1.16 or older: those
  versions have no other paywall, and pausing it locks them out.

## Measuring

Compare paywalls by name, not by date, because both are live at once.

- `PaywallModel.analyticsName` names the design (`collector_slab`). Change it
  whenever the design changes.
- PostHog `paywall_presented`, `paywall_dismissed` and the `purchase_attempt_*`
  events carry the name as `paywall`. Superwall paywalls read
  `superwall_<name in Superwall>`. In 1.17 (204) only the presented and dismissed
  events of the native paywall have it. In 1.16 and older nothing does.
- The gift counts as a paywall of its own, `gift_brick_box`, with its own
  `paywall_view_id`. Buying from it records one dismissal, the gift's.
- RevenueCat gets the customer attribute `purchase_paywall` when a purchase
  succeeds, and not before. Its charts use a customer's latest value, so tagging
  a view would move earlier revenue to the wrong paywall.
- [Paywall comparison](https://us.posthog.com/project/568935/insights/dHVsH6U0)
  matches purchases to paywalls by `paywall_view_id`, so it covers builds from
  before the name was added. The Superwall baseline from 29 November to
  29 December 2026 is 18 buyers out of 132 people (13.6%), trials included.
- Both paywalls sell the same monthly product, `com.brickval.app.pro.monthly.999`
  (US$9.99, AUD 14.99). RevenueCat's `default` offering sold
  `com.brickval.app.pro.monthly` until 29 December 2026, about 03:10 UTC. That one
  was set at AUD 9.99, which is US$5.99. The 16 people who saw the native paywall
  before the switch saw the lower price, and none of them bought.
- The native paywall takes its prices from that offering, so changing the product
  there changes the app without a release.
- 1.17 also changed onboarding, so check purchases per install as well.
