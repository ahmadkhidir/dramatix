# Dramatix Roadmap

## Overview
This roadmap outlines the phased development of Dramatix, from MVP through advanced features. Dramatix delivers video from day one via its two-stage pipeline — no still-image-only phase. The roadmap balances rapid time-to-market with a foundation that scales to multi-model abstraction, multi-language dubbing, and enterprise features.

> **Note on dates**: The dates shown are aspirational targets assuming development begins in mid-2026. Actual milestones depend on team size, model API availability, and beta feedback velocity. Phases may shift based on real-world constraints — the sequencing and dependencies between phases are more important than specific calendar dates.

## Timeline Summary

```mermaid
gantt
    title Dramatix Development Phases
    dateFormat  YYYY-MM-DD
    axisFormat  %b %Y

    section Phase 1 - MVP
    Core story and character input       :p1a, 2026-06-15, 2026-08-31
    Scene planner and segmentation       :p1b, 2026-07-15, 2026-09-15
    Structured prompt builder          :p1c, 2026-08-01, 2026-10-15
    Stage 1: Scene image gen - Spotlight :p1d, 2026-09-01, 2026-10-31
    Stage 2: Video gen - Spotlight       :p1e, 2026-09-15, 2026-11-15
    Preview player and basic editing     :p1f, 2026-10-01, 2026-11-30
    Export and sharing - 9:16 and 16:9   :p1g, 2026-11-01, 2026-12-15
    Beta testing and launch              :p1h, 2026-12-01, 2027-01-31

    section Phase 2 - Growth
    Model abstraction - Spotlight, Limelight, Premiere  :p2a, 2027-01-15, 2027-03-31
    Cast library and character reuse     :p2b, 2027-02-01, 2027-04-15
    Advanced scene editor              :p2c, 2027-03-01, 2027-05-31
    Credit-based monetization          :p2d, 2027-02-01, 2027-03-31
    Collaboration and team workspaces    :p2e, 2027-05-01, 2027-07-31

    section Phase 3 - Advanced
    Multi-language dubbing               :p3a, 2027-07-01, 2027-09-30
    Branching dialogue and interactive   :p3b, 2027-08-01, 2027-11-30
    Direct platform publishing         :p3c, 2027-09-01, 2027-10-31
    API and enterprise features          :p3d, 2027-10-01, 2028-01-31
```

---

## Phase 1: MVP — Core Dialogue Video Generation
**Target: Q4 2026 – Q1 2027**

### Goal
Launch a functional platform that generates multi-character dialogue video stories using a single model with the two-stage pipeline. Users can define characters, write dialogue, and receive watchable video segments.

### Key Deliverables

| Deliverable | Description | Priority |
|-------------|-------------|----------|
| **Story & Character Input** | Flutter mobile app for story premise, genre, audience. Character creation wizard with visual, voice, and personality attributes. Support for 1-4 characters per story. | P0 |
| **Scene Planner** | Auto-segment stories into scenes. Users define setting, dialogue lines per character, emotional annotations. Drag-and-drop scene reordering. | P0 |
| **Structured Prompt Builder** | Assembles Stage 1 and Stage 2 prompts from scene plan, character profiles, and continuity context. Handles reference image selection (scene image + up to 2 char refs). | P0 |
| **Stage 1: Scene Image Gen** | Integrate one image model. Generate scene frames capturing all characters + setting. ~2-5 second generation target. | P0 |
| **Stage 2: Video Gen** | Integrate one video model (Spotlight). Generate animated segments with dialogue audio, lip-sync, and character performance. ~15-45 second target for 30-second segments. | P0 |
| **Continuity State Manager** | Track character emotional state, last scene image, plot summary across segments. Feed context into each generation pass. | P0 |
| **Preview Player** | Inline video playback with play/pause/scrub. Segment-by-segment review flow. | P0 |
| **Basic Editing** | Regenerate individual segments. Simple dialogue line editing triggers segment regeneration. | P1 |
| **Export** | Download as MP4 in 9:16 and 16:9. 720p free tier, 1080p paid. Basic concatenation of approved segments. | P1 |
| **Free Tier + Beta Credits** | 3 free credits for trial. 50 beta credits per invited tester. Watermark on free tier exports. | P1 |

### Milestones

| Milestone | Target | What Ships |
|-----------|--------|-----------|
| **M1: Prompt Engine + Character System** | Month 1-2 | Story input, character wizard, structured prompt builder, scene planner |
| **M2: Single-Model Generation** | Month 3-4 | Stage 1 + Stage 2 integration with one provider, continuity state, basic preview |
| **M3: Editing + Export** | Month 5-6 | Regeneration, dialogue editing, MP4 export, concatenation |
| **M4: Beta Launch** | Month 7 | Invite-only beta, feedback collection, bug fixes, performance tuning |
| **M5: Public Launch** | Month 8 | Free tier open to all, credit packs available, marketing push |

### Success Metrics
- Average story generation time (5 scenes): <5 minutes
- Stage 1 generation: <5 seconds per scene
- Stage 2 generation (30 sec): <45 seconds per scene
- First-segment retry rate: <20%
- Beta user satisfaction: >4/5
- Beta → paid conversion intent: >25%

---

## Phase 2: Growth — Model Abstraction & Power Features
**Target: Q2 – Q3 2027**

### Goal
Expand to multiple models with the abstraction layer, introduce the cast library for character reuse, add collaboration, and launch the full monetization system.

### Key Deliverables

| Deliverable | Description | Priority |
|-------------|-------------|----------|
| **Model Abstraction Layer** | Adapter pattern for multiple providers. User-facing Spotlight/Limelight/Premiere labels. Auto-routing based on scene requirements. Fallback routing on provider failure. | P0 |
| **Limelight & Premiere Integration** | Add 2 additional video model providers with distinct quality/cost profiles. Users choose per story or per segment. | P0 |
| **Cast Library** | Save characters as reusable "cast members." Import from library into new stories. Auto-casting suggestions based on story premise. Community sharing (optional). | P0 |
| **Advanced Scene Editor** | Rich dialogue editor with emotional annotation, pause timing, intensity controls. Action choreography between lines. Scene duration estimation. | P1 |
| **Monetization System** | Credit packs, subscriptions, payment processing, credit balance tracking, usage analytics. Free tier with watermark and limits. | P0 |
| **Collaboration** | Team workspaces with owner/editor/viewer roles. Shared character libraries. Comment and review on specific scenes. | P1 |
| **Subtitles** | Auto-generated from dialogue script. Burn-in rendering. SRT download. Editable before export. | P1 |
| **Quality Validator** | Automated quality scoring (0-1). Stage-isolated retry logic. Retry budget management. User-facing quality indicators. | P1 |

### Milestones

| Milestone | Target | What Ships |
|-----------|--------|-----------|
| **M6: Model Abstraction** | Month 9-10 | Adapter pattern, Spotlight/Limelight/Premiere labels, provider routing, fallback logic |
| **M7: Cast Library** | Month 10-11 | Save/import characters, auto-casting, character management UI |
| **M8: Monetization** | Month 11-12 | Stripe integration, credit system, subscription management, usage dashboard |
| **M9: Collaboration + Subtitles** | Month 13-15 | Team workspaces, shared casts, subtitle generation and editing |

### Success Metrics
- 3 active model providers behind abstraction layer
- Average cast library size: >10 characters per active user
- Team workspace adoption: >15% of paid users
- Monthly churn: <8%
- Gross margin: >60%

---

## Phase 3: Advanced — Multi-Language, Branching & Platform
**Target: Q4 2027 – Q1 2028**

### Goal
Unlock global markets with multi-language dubbing, introduce interactive/branching stories, integrate direct platform publishing, and launch enterprise features.

### Key Deliverables

| Deliverable | Description | Priority |
|-------------|-------------|----------|
| **Multi-Language Dubbing** | Generate the same scene with characters speaking 50+ languages. Preserve voice characteristics and lip-sync per language. Language auto-detection from user locale. | P1 |
| **Branching Dialogue** | Define choice points where character responses change story direction. Generate multiple scene branches. Viewer-facing interactive mode for choose-your-own-adventure. | P2 |
| **Direct Platform Publishing** | One-click publish to TikTok, Instagram, YouTube. OAuth integration. Auto-format to platform-native aspect ratios. Scheduled publishing. | P1 |
| **API Access** | REST API for developers. Webhook callbacks on generation completion. SDK wrappers (JS, Python). Rate limiting and API key management. | P2 |
| **Enterprise Features** | SSO (SAML/OIDC). Custom model configurations. White-label export. Dedicated support SLA. Volume licensing. Usage analytics dashboard. | P2 |
| **Template Marketplace** | User-submitted story templates. Browse by genre, character count, duration. One-click remix. Creator revenue share. | P3 |
| **Mobile App Polish** | Native iOS and Android via Flutter. Push notifications on generation completion. Offline draft editing. Camera integration for reference image upload. Deep linking for shared stories. | P0 |
| **Web App** | Responsive web application for desktop/tablet access via existing Flutter codebase. Feature parity with mobile app. Progressive Web App support. | P2 |

### Milestones

| Milestone | Target | What Ships |
|-----------|--------|-----------|
| **M10: Multi-Language Dubbing** | Month 16-18 | 50+ language support, voice preservation, lip-sync adaptation |
| **M11: Platform Publishing** | Month 18-19 | TikTok/Instagram/YouTube OAuth, one-click publish, scheduled posts |
| **M12: Branching Stories** | Month 19-22 | Choice points, branch generation, interactive viewer mode |
| **M13: API & Enterprise** | Month 22-24 | REST API, SSO, white-label, dedicated support |
| **M14: Web + Marketplace** | Month 24+ | Responsive web app, template marketplace, creator economy |

### Success Metrics
- Languages supported: 50+
- Multi-language dubbing adoption: >20% of Pro+ users
- API integration partners: >10
- Enterprise contracts: >5
- Stories published directly to social platforms: >10K/month

---

## Risks & Dependencies

| Risk | Impact | Mitigation | Owner |
|------|--------|------------|-------|
| Video model API deprecation (Phase 1) | Blocks generation | Start with 2 providers; build adapter abstraction early | Engineering Lead |
| Prompt quality inconsistency | Poor video output, high retry rate | Invest in prompt templates + wizards; user feedback loop | AI/ML Lead |
| High generation cost burns free tier budget | Negative unit economics | Strict free tier limits (3 credits); monitor cost per free user weekly | Product + Finance |
| Model abstraction complexity delays Phase 2 | Slower feature delivery | Scope Phase 1 to single model; Phase 2 adds abstraction incrementally | Engineering Lead |
| Multi-language lip-sync quality (Phase 3) | Poor dubbing experience | Research provider capabilities before committing; beta test with 5 languages first | AI/ML Lead |
| Platform API rate limits (publishing) | Publishing failures | Queue-based publishing with retry; fallback to manual download | Backend Lead |
| Competition launches similar features | Loss of differentiation | Accelerate unique features (character continuity, cast library); emphasize model abstraction as moat | Product |

---

## Summary

| Phase | Timeline | Focus | Key Output |
|-------|----------|-------|-----------|
| **Phase 1 — MVP** | Q4 2026 – Q1 2027 | Single-model video generation, character input, basic editing + export | Working product, beta users, first revenue |
| **Phase 2 — Growth** | Q2 – Q3 2027 | Model abstraction, cast library, monetization, collaboration | Multi-model platform, paying users, team adoption |
| **Phase 3 — Advanced** | Q4 2027 – Q1 2028 | Multi-language, branching, platform publishing, enterprise | Global reach, interactive stories, B2B revenue |

Dramatix's phased approach delivers video from day one while building the model abstraction and character continuity moats that defend against big-tech competition.
