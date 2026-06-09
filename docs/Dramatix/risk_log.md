# Dramatix Risk Log

## Purpose
Centralized register of identified risks across product, technology, business, and legal domains. Each risk is rated by likelihood and impact, with assigned mitigation strategies.

---

## Risk Rating Matrix

| Likelihood \ Impact | Minor | Moderate | Major | Critical |
|--------------------|-------|----------|-------|----------|
| **Very Likely (5)** | 5 | 10 | 15 | **20** |
| **Likely (4)** | 4 | 8 | 12 | **16** |
| **Possible (3)** | 3 | 6 | 9 | **12** |
| **Unlikely (2)** | 2 | 4 | 6 | **8** |
| **Rare (1)** | 1 | 2 | 3 | **4** |

**Score = Likelihood × Impact.** Score ≥ 12 requires active mitigation. Score ≥ 16 is a red-flag risk.

---

## Risk Register

### Technology Risks

| # | Risk | Description | Likelihood | Impact | Score | Mitigation | Owner | Status |
|---|------|-------------|------------|--------|-------|------------|-------|--------|
| T-01 | **Multi-character visual inconsistency** | Characters look different across segments — hairstyle, clothing, or facial structure drifts between scenes | Likely (4) | Critical (5) | **20** | Reference image anchoring per character; scene image chain carries visual context forward; quality validator checks character consistency; user can upload canonical refs | Engineering | 🔴 Active |
| T-02 | **Video model API deprecation or downtime** | Provider (Kling, Veo, Gemini, etc.) deprecates an API version, changes pricing dramatically, or experiences extended downtime | Likely (4) | Critical (5) | **20** | Adapter pattern isolates provider logic; 2+ active providers at all times; automatic fallback routing; provider health monitoring with alerting | Engineering | 🔴 Active |
| T-03 | **Stage 2 video generation quality failure** | Generated video has garbled lip-sync, unnatural character movement, or dialogue/audio misalignment | Likely (4) | Major (4) | **16** | Stage 2 retry with refined prompt (max 3 attempts); scene image preserves Stage 1 investment so Stage 2 can be retried independently | Engineering | 🔴 Active |
| T-04 | **Prompt engineering complexity overwhelms users** | Despite internal prompt handling, the character and scene definition workflow requires enough detail that users could feel overwhelmed and abandon before generating anything | Possible (3) | Major (4) | **12** | Sane defaults for all character/scene attributes; guided first-story flow; progressive disclosure of advanced options; users never see the prompt layer — only character profiles and dialogue | Product | 🟡 Mitigating |
| T-05 | **Generation latency exceeds expectations** | Video generation (Stage 2) takes 60+ seconds per segment, frustrating users accustomed to near-instant AI tools | Likely (4) | Moderate (3) | **12** | Streaming progress per stage (thumbnail → video); pre-generate scene images for upcoming segments; model tier selection lets users trade quality for speed | Engineering | 🟡 Mitigating |
| T-06 | **Continuity state bloat in long stories** | 20+ scene stories accumulate excessive context, exceeding model prompt limits or causing generation drift | Possible (3) | Major (4) | **12** | Continuity state summarization after N segments; user-reviewable context summaries; truncate dialogue history to last 3 scenes only | Engineering | 🟡 Mitigating |
| T-07 | **Scene image quality as bottleneck** | A poor Stage 1 scene image cascades into a poor Stage 2 video regardless of video model quality | Possible (3) | Major (4) | **12** | Stage 1 retry is cheap (0.2 credits); allow user to upload custom scene images; quality gate before proceeding to Stage 2 | Engineering | 🟡 Mitigating |
| T-08 | **Firebase Auth single point of failure** | Firebase Auth outage prevents all users from signing in, creating accounts, or validating sessions — blocking 100% of authenticated functionality | Rare (1) | Critical (5) | **5** | Firebase has 99.95%+ SLA; implement cached JWT validation window (1 hour) to survive brief outages; monitor Firebase status page and alert on degradation | Engineering | 🟢 Monitoring |

### Business Risks

| # | Risk | Description | Likelihood | Impact | Score | Mitigation | Owner | Status |
|---|------|-------------|------------|--------|-------|------------|-------|--------|
| B-01 | **Low conversion from free to paid** | Free tier users (3 credits) don't see enough value to purchase credit packs or subscribe | Likely (4) | Critical (5) | **20** | Free tier produces one complete short story (not a teaser); showcase premium quality difference via model tier comparison; first-purchase 50% discount; credit expiry encourages re-engagement | Product | 🔴 Active |
| B-02 | **Video generation costs outpace revenue** | Per-segment API costs rise faster than projected, eroding margins on credit packs and subscriptions | Likely (4) | Critical (5) | **20** | Real-time cost monitoring per segment; provider arbitrage (route to cheapest model meeting quality threshold); negotiate bulk discounts at scale; cost caps per user per month | Finance + Eng | 🔴 Active |
| B-03 | **Market confusion: "another AI video tool"** | Users dismiss Dramatix as just another text-to-video generator and miss the dialogue/character differentiation | Likely (4) | Major (4) | **16** | Positioning: "Character-driven video stories, not narrated clips"; demo content showing multi-character dialogue; comparison pages vs. Runway/Pika; landing pages per persona | Marketing | 🔴 Active |
| B-04 | **High churn among individual creators** | B2C creators use their initial credits, produce a few stories, then don't return | Possible (3) | Major (4) | **12** | Cast library creates stickiness (characters users don't want to lose); email prompts with story ideas; seasonal/holiday templates; "streak" rewards for weekly creation | Product + Marketing | 🟡 Mitigating |
| B-05 | **Credit pack buyers don't repurchase** | One-time pack buyers treat Dramatix as a novelty and never buy again | Possible (3) | Major (4) | **12** | Subscriptions provide recurring baseline; push unused-credit reminders; introduce limited-time character/story events; social sharing drives re-engagement | Product | 🟡 Mitigating |
| B-06 | **Negative viral content from Dramatix** | A user-generated dialogue story goes viral for offensive, harmful, or controversial character content | Possible (3) | Critical (5) | **15** | Content moderation on input dialogue and generated output; watermark on free tier for traceability; rapid takedown process; clear ToS prohibiting harmful content | Legal + Product | 🟡 Mitigating |

### Legal & Compliance Risks

| # | Risk | Description | Likelihood | Impact | Score | Mitigation | Owner | Status |
|---|------|-------------|------------|--------|-------|------------|-------|--------|
| L-01 | **Copyright infringement in generated video** | Model generates characters, settings, or dialogue resembling existing copyrighted works (films, shows, games) | Likely (4) | Critical (5) | **20** | Prompt filters against known IP terms; output similarity scanning (future); user indemnification clause in ToS; DMCA takedown process; clear user ownership of output with platform safe harbor | Legal | 🔴 Active |
| L-02 | **Celebrity/real-person likeness generation** | Users prompt for characters resembling real people (celebrities, politicians) without consent — higher risk for video than still images | Possible (3) | Critical (5) | **15** | Input filtering for celebrity names; character generation refusal for known public figures; terms explicitly forbid impersonation; likeness detection in outputs (future) | Legal + Engineering | 🟡 Mitigating |
| L-03 | **IP ownership ambiguity for AI-generated characters** | Who owns a character created by the system — the user, the platform, or the underlying model provider? | Likely (4) | Major (4) | **16** | Clear ToS: user owns characters and stories they create; platform owns the generation engine; provider ToS reviewed for output ownership clauses; monitor AI copyright case law | Legal | 🔴 Active |
| L-04 | **Children's privacy and content safety (COPPA/GDPR-K)** | Parents and educators may create content involving children; platform must handle children's data and generated child-character content carefully | Possible (3) | Critical (5) | **15** | No account creation for under-13 without verified parental consent; restrict child-character generation to cartoon/non-realistic styles; content moderation on child-character dialogue | Legal + Product | 🟡 Mitigating |
| L-05 | **GDPR/CCPA data privacy compliance** | User stories, character profiles, dialogue scripts, and voice profiles contain personal data requiring privacy regulation compliance | Likely (4) | Major (4) | **16** | Data encryption at rest and in transit; right to access and deletion; data processing agreement; privacy-by-design (minimize stored dialogue, auto-delete free tier content after inactivity) | Legal + Engineering | 🔴 Active |
| L-06 | **AI-generated voice and likeness rights** | Character voices generated by AI may raise right-of-publicity concerns; unclear legal landscape for synthetic voices | Possible (3) | Major (4) | **12** | Use only licensed/synthetic voice profiles; no voice cloning of real individuals; disclose AI-generated nature of voices in export metadata | Legal + Engineering | 🟡 Mitigating |
| L-07 | **Content moderation for dialogue-driven content** | Unlike narrated stories, character dialogue can express harmful sentiments "in character" — harder to distinguish from platform-endorsed content | Likely (4) | Major (4) | **16** | Proactive dialogue filtering for hate speech, harassment, violence; context-aware moderation (fictional villain monologue vs. targeted harassment); user reporting; age-gated content categories | Legal + Engineering | 🔴 Active |

### Market Risks

| # | Risk | Description | Likelihood | Impact | Score | Mitigation | Owner | Status |
|---|------|-------------|------------|--------|-------|------------|-------|--------|
| M-01 | **Big tech absorbs the niche** | OpenAI (Sora), Google (Veo, Gemini), or Meta add multi-character dialogue features, making Dramatix's differentiation obsolete | Possible (3) | Critical (5) | **15** | Build defensible IP: character continuity engine, prompt orchestration, cast library lock-in; focus on UX depth over generation breadth; move faster than big tech can iterate | Product | 🟡 Mitigating |
| M-02 | **Model provider enters the application layer** | Kling, Veo, Gemini, or others build their own dialogue-generation frontend, cutting off Dramatix's access or competing directly | Unlikely (2) | Critical (5) | **10** | Model abstraction ensures no single-provider dependency; build value on orchestration + continuity, not raw generation; cultivate direct user relationships | Product + Business | 🟢 Monitoring |
| M-03 | **Generated dialogue quality disappoints** | Character conversations feel stilted, generic, or "AI-sounding" — failing the core value proposition | Likely (4) | Major (4) | **16** | Invest in dialogue-specific prompt engineering; allow users to edit dialogue before generation; character personality traits drive distinct speech patterns; beta test dialogue quality extensively | Product + AI/ML | 🔴 Active |
| M-04 | **Low adoption among target personas** | None of the six target personas (creators, parents, educators, marketers, writers, game devs) adopt at expected rates | Possible (3) | Critical (5) | **15** | Launch with free beta to identify best-performing persona; pivot focus to highest-engagement segment; persona-specific landing pages and templates | Product + Marketing | 🟡 Mitigating |

### Operational Risks

| # | Risk | Description | Likelihood | Impact | Score | Mitigation | Owner | Status |
|---|------|-------------|------------|--------|-------|------------|-------|--------|
| O-01 | **Video storage and CDN costs outpace projections** | Each story produces multiple video segments; storage and delivery costs grow faster than modeled | Likely (4) | Major (4) | **16** | Compress video assets aggressively; auto-delete free tier videos after 30 days; implement cold storage for inactive stories; CDN caching for popular/shared content | Engineering + Finance | 🔴 Active |
| O-02 | **Concurrent generation overload** | Multiple users generating video simultaneously saturates API rate limits or compute resources | Possible (3) | Major (4) | **12** | Queue-based generation with priority lanes (paid > free); auto-scaling infrastructure; rate limiting on free tier; provider-level rate limit monitoring | Engineering | 🟡 Mitigating |
| O-03 | **Team lacks video AI / dialogue generation expertise** | Building a two-stage video pipeline with character continuity requires specialized skills not yet on the team | Possible (3) | Major (4) | **12** | Hire or contract ML engineers with video generation experience; start with managed provider APIs (no self-hosted models); leverage provider documentation and support | HR + Engineering | 🟡 Mitigating |
| O-04 | **Multilingual content moderation gap** | Dialogue moderation works in English but fails for non-English languages, creating safety gaps | Possible (3) | Critical (5) | **15** | Start with English-only launch; add language-specific moderation models before expanding; human review pipeline for reported non-English content | Legal + Engineering | 🟡 Mitigating |
| O-05 | **Flutter mobile platform limitations** | Flutter video player performance on low-end devices, WebSocket stability on unreliable mobile networks, platform-specific IAP implementation complexity | Likely (4) | Moderate (3) | **12** | Target iOS 15+ / Android 10+ to ensure baseline hardware; test VideoPlayer on representative low-end devices; implement WebSocket reconnection with exponential backoff; use platform-specific IAP plugins (in_app_purchase) | Engineering | 🟡 Mitigating |

---

## Top 5 Critical Risks (Requiring Immediate Action)

| Rank | ID | Risk | Score | Mitigation Deadline |
|------|----|------|-------|-------------------|
| 1 | T-01 | Multi-character visual inconsistency | **20** | Before MVP beta |
| 2 | T-02 | Video model API deprecation | **20** | Before MVP launch |
| 3 | B-01 | Low free-to-paid conversion | **20** | Before monetization launch |
| 4 | B-02 | Video generation costs outpace revenue | **20** | Continuous (cost monitoring from day 1) |
| 5 | L-01 | Copyright infringement in generated video | **20** | Before public launch |

---

## Risk Review Cadence

| Frequency | Activity | Participants |
|-----------|----------|-------------|
| **Weekly (during active dev)** | Review active (🔴) risks, update status, check mitigation progress | Product + Engineering leads |
| **Monthly** | Full risk register review, add new risks, retire resolved ones | Full team |
| **Quarterly** | Strategic risk assessment, competitive landscape refresh, model provider health check | Product + Leadership |

---

## Risk Response Playbooks

### T-01: Multi-Character Visual Inconsistency
1. Detected by quality validator comparing character output to reference images
2. If single character drifts: regenerate segment with stronger reference weighting
3. If multiple characters drift: regenerate scene image (Stage 1) with explicit per-character appearance tokens
4. If persistent across 3+ retries: flag segment for user review with side-by-side comparison
5. Long-term: build character embedding fingerprinting for automated drift detection

### B-01: Low Free-to-Paid Conversion
1. Analyze free tier funnel: do users complete story creation? Generate all 3 segments? Export? Share?
2. If drop-off at character creation: simplify wizard, add AI-suggested characters
3. If drop-off at generation: improve generation speed, add progress indicators
4. If drop-off after free credits: A/B test "unlock premium model" vs. "buy more credits" CTAs
5. Survey churning users: "What would make Dramatix worth paying for?"

### B-02: Video Generation Costs Outpace Revenue
1. Triggered when cost per segment exceeds 60% of average revenue per credit
2. Immediate: route all generation to lowest-cost provider meeting minimum quality
3. Short-term: adjust Premiere pricing upward; reduce free tier segment duration
4. Medium-term: renegotiate provider contracts; explore self-hosted model options
5. Escalate to leadership if margin drops below 30% for 2 consecutive weeks

### L-01: Copyright Infringement
1. Detected via user report, DMCA notice, or proactive content scan
2. Immediate: take down flagged content; notify user
3. Investigate: was the infringement in the prompt (user input) or model output?
4. If prompt-driven: warn user; repeated violations → account suspension
5. If model-driven: add IP filter to prompt builder; report to model provider
6. Legal review: does the output constitute fair use / transformative work?

---

## Summary
The risk register captures **30 risks** across technology (8), business (6), legal (7), market (4), and operational (5) domains. **19 risks score ≥ 12** and require active mitigation. The top priorities are character consistency (T-01), model provider dependency (T-02), monetization conversion (B-01), cost management (B-02), and copyright compliance (L-01) — all scoring 20 and requiring resolution before or immediately after launch.
