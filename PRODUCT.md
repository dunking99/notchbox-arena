# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

<!-- Inferred: a native macOS app (Swift sources) that renders its panels from HTML in a web view. Design labs are standalone HTML files. Confirm if wrong. -->

## Users
One person: the app's author, using their own MacBook all day. They glance at the notch while working to check music, devices and system state, and rarely stop to read.

## Product Purpose
NotchBox turns the MacBook notch into a small dashboard. It shows now-playing music from Spotify, device battery, Claude usage, CPU, memory, storage, Wi-Fi and VPN. Success is that any state can be understood in about a second without opening an app.

## Positioning
It lives in the hardware notch itself and is designed like a first-party Apple surface: real product renders, one ring per metric, almost no text.

## Operating Context
- The panel is 800×343 and has light frosted (`body.v5`) and dark glass (`body.v6`) themes, defined in `Sources/HomeHTML.swift`.
- Design labs are single-file HTML mocks in `Design/`, used to choose designs before they are built in Swift.
- The music source is Spotify. The local cover on hand is `Art/Album Cover - Brothers in Arms.jpg`.

## Capabilities and Constraints
- Music data available: title, artist, cover, position, duration, play state, liked state, next and previous.
- No BPM, key, energy or lyrics data exists. Do not invent them as real features. Demonstration values must be labelled as demo data.
- Text stays at 11px or larger, and both themes need AA contrast.

## Brand Commitments
- The visual language is Apple-grammar: a product render inside a single round-capped ring, frosted cards, and `-apple-system` type.
- Colour is used only for meaning (system green and red). Text is kept to the minimum.
- The author considers the device-ring widget to be, for all intents and purposes, Apple's design language, and wants new modules to match it.

## Evidence on Hand
- The device-ring widget markup and CSS in `Sources/HomeHTML.swift` (lines 66–81 and the `.devc` markup).
- Screenshots in `Design Inspiration/`.
- Earlier music labs in `Design/Music/`. The author rejected them as empty, messy or full of useless content.

## Product Principles
- One idea per surface, and nothing that isn't useful.
- The object is the interface; data is a thin line around it.
- Balance matters more than quantity: not too much, not too little.
- Everything must work in both themes.

## Accessibility & Inclusion
Text at 11px or larger, AA contrast, visible keyboard focus, and `prefers-reduced-motion` respected.
