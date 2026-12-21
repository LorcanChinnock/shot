# Product

<!-- impeccable:product-schema 1 -->

Written from AGENTS.md on 2026-12-16 without an interview. Lorcan reviews it in the website PR.

## Platform

web

The marketing site and guide in `site/` are web. The app is native macOS 15+ (AppKit and SwiftUI) and follows `docs/architecture/design-system.md`.

## Users

- The quick sharer, first: takes a screenshot, maybe adds an arrow, pastes it. Every default is set for them.
- The explainer: support staff, teachers, managers and testers showing how to do something.
- The polisher: designers, marketers and writers making images and clips for docs and social posts.
- The AI assistant user: asks Claude, ChatGPT or another assistant about their screen.

## Product Purpose

A menu bar app for screenshots, annotation, screen recording and GIF export. Fast, convenient and free of bloat for the main use, with more tools built in but out of the way until asked for.

## Capabilities and Constraints

- Nothing may slow down or clutter the capture, copy and save path.
- The default is the simplest state. Extra tools, panels and controls start off.
- No feature flags. No jargon outside reference pages.

## Brand Commitments

The name Shot, the logo and the yellow. The app follows its own design system (`docs/architecture/design-system.md`, `docs/redesign/spec.md`). The site follows `site/DESIGN.md`: Shot's job pulled apart on yellow, with the capture, the editor and the pasted result pressing together as you scroll, and real footage of Shot below.

## Evidence on Hand

Demo apps with made-up data (`Samples/MugCo`, `docs/demo`) and media in `docs/media`. No usage data, testimonials or press: do not invent any.

## Accessibility & Inclusion

Light, dark and increased contrast, keyboard only, VoiceOver, reduce motion, and eight translated languages.
