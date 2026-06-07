# Dramatix Monetization Strategy

## Overview
Dramatix uses a **credit-based model** where users purchase credit packs and spend credits per video segment generated. Video generation is inherently more expensive than still-image storyboarding, so Dramatix commands a higher price point than image-plus-audio tools — justified by the significantly higher perceived value of animated, character-driven video vs. narrated stills. Credits align revenue with compute costs, scale with usage, and allow flexible pricing across model quality tiers.

---

## Core Model: Credit System

### What is a Credit?
- **1 Credit = 1 video segment** (up to 60 seconds, using the base model — Spotlight)
- A 30-second scene with 2 characters talking = **1 credit**
- Limelight (higher quality, optimized for expressive faces and dramatic scenes): **1.5 credits** per segment
- Premiere (premium quality, best for complex action and wide shots): **2 credits** per segment
- Segments exceeding 60 seconds: **+1 credit per additional 30 seconds** (or fraction thereof)
- A typical short story (5 scenes × 30 sec each, Spotlight) = **5 credits**
- A medium story (10 scenes × 45 sec each, Limelight) = **15 credits**

### Credit Consumption Rules

| Action | Credit Cost | Notes |
|--------|-------------|-------|
| Generate full segment (Spotlight, ≤60 sec) | 1 | Standard generation |
| Generate full segment (Limelight, ≤60 sec) | 1.5 | Higher quality model |
| Generate full segment (Premiere, ≤60 sec) | 2 | Premium quality model |
| Additional 30 seconds over 60s (any model) | +1 | Pro-rated; minimum +1 |
| Regenerate Stage 1 only (scene image) | 0.2 | Cheap isolated retry |
| Regenerate Stage 2 only (video) | 0.5 | Discounted video-only retry |
| Generate character reference image | 0.2 | Per character, per image |
| Export with subtitles (burn-in) | 0.5 | Per story |
| Multi-language dubbing (per language) | 1 per segment | Studio-only; draws from monthly subscription credits |

---

## Pricing Tiers

### Free Tier — "Preview"

| Item | Detail |
|------|--------|
| **Price** | $0 |
| **Credits** | 3 (one short story) |
| **Model** | Spotlight only |
| **Max segment duration** | 30 seconds |
| **Max story length** | 5 scenes |
| **Aspect ratios** | 9:16 only |
| **Watermark** | Small Dramatix logo, bottom-right |
| **Export resolution** | 720p |
| **Cast library** | Up to 5 characters |
| **Purpose** | Onboarding, trial, shareable samples |

### Credit Packs (Core Revenue)

> **MVP (Phase 1)**: Only Sample and Creator packs are available at launch. Pro and Studio packs are introduced in Phase 2 alongside the full monetization system (F-104).

| Pack | Credits | Price | Price/Credit | Best For |
|------|---------|-------|-------------|----------|
| **Sample Pack** | 10 | $9 | $0.90 | First purchase, try Limelight |
| **Creator Pack** | 30 | $22 | $0.73 | Hobbyist, 5-6 short stories |
| **Pro Pack** | 100 | $59 | $0.59 | Regular creator, 15-20 stories |
| **Studio Pack** | 300 | $149 | $0.50 | High-volume, team usage |

### Subscription Plans (Monthly)

| Tier | Price | Credits/mo | Bonus Features |
|------|-------|------------|----------------|
| **Creator** | $19/mo | 35 ($0.54/credit) | No watermark, all aspect ratios, 1080p export, priority queue |
| **Pro** | $49/mo | 100 ($0.49/credit) | All models, cast library unlimited, subtitles included, team workspace (3 seats) |
| **Studio** | $129/mo | 300 ($0.43/credit) | 4K export, multi-language dubbing included, team workspace (10 seats), API access |
| **Enterprise** | Custom | Custom | SSO, dedicated support, custom models, SLA, volume discounts |

> **Hybrid model**: Subscribers get a monthly credit allowance. If they exhaust it, they can top up with credit packs at their subscription's effective rate. Unused credits roll over for 1 month on Creator, 2 months on Pro/Studio.

---

## Unit Economics

### Estimated Cost to Serve Per Segment (30 seconds, Spotlight)

| Stage | Component | Provider | Est. Cost | Notes |
|-------|-----------|----------|-----------|-------|
| **Stage 1** | Scene image gen | Image model (Gemini / SDXL-tier) | $0.01 – $0.05 | One image per segment |
| **Stage 2** | Video gen (30 sec) | Video model (Kling/Veo-tier) | $0.08 – $0.30 | Model-dependent; bulk discounts |
| **Text Gen** | LLM (auto-segment, char suggestions) | Text model (Gemini) | $0.001 – $0.005 | Per story (not per segment); negligible marginal cost |
| **Overhead** | Prompt building, routing, storage, CDN | Internal infra | $0.02 – $0.05 | Compute + bandwidth + storage |
| **Total per segment** | | | **$0.11 – $0.40** | Varies by model, provider, duration |

### Cost Escalation by Model Tier

| Model | Est. Stage 2 Cost (30 sec) | Total Cost/Segment | Credits/Segment | Effective Cost |
|-------|---------------------------|-------------------|-----------------|---------------|
| Spotlight (standard) | $0.08 – $0.30 | $0.11 – $0.40 | 1 | $0.11 – $0.40 |
| Limelight (high quality) | $0.20 – $0.55 | $0.23 – $0.65 | 1.5 | $0.15 – $0.43 |
| Premiere (premium) | $0.45 – $1.00 | $0.48 – $1.10 | 2 | $0.24 – $0.55 |

### Margin Analysis (Spotlight, 30 sec segment)

| Pricing Scenario | Revenue/Credit | Avg Cost/Segment | Gross Margin |
|-----------------|---------------|-----------------|-------------|
| Sample Pack ($9 for 10) | $0.90 | $0.25 avg | **~72%** |
| Creator Pack ($22 for 30) | $0.73 | $0.25 avg | **~66%** |
| Pro Pack ($59 for 100) | $0.59 | $0.25 avg | **~58%** |
| Studio Pack ($149 for 300) | $0.50 | $0.25 avg | **~50%** |
| Creator Sub ($19 for 35) | $0.54 | $0.25 avg | **~54%** |
| Pro Sub ($49 for 100) | $0.49 | $0.25 avg | **~49%** |

> Margins improve over time as AI API costs decline and bulk provider contracts are negotiated. Premiere margins are tighter (~35-45%) but justified by premium positioning and lower volume.

---

## Go-to-Market Pricing Strategy

### Phase 1: Beta (Months 1-2)
- **Invite-only beta** with 50 free credits per beta user (Spotlight only)
- Collect data: average scenes per story, average segment duration, regeneration rates, model preferences
- Validate willingness to pay via surveys and beta exit interviews
- Seed content: encourage beta users to share generated stories on social media

### Phase 2: Public Launch (Months 3-4)
- **Free tier (3 credits)** for everyone — one complete short story to experience the full value
- Launch **Sample Pack ($9)** and **Creator Pack ($22)** as low-friction entry points
- **Launch-week promo**: "First pack 50% off" to drive initial conversions
- Referral program: "Give 5 free credits, get 5 free credits"

### Phase 3: Subscriptions & Premium Models (Months 5-6)
- Introduce **Creator** and **Pro** subscriptions for power users
- Unlock **Limelight** and **Premiere** for paid tiers
- **Founder's Plan**: Early adopters get 30% off annual subscription (lifetime)
- Launch **multi-language dubbing** as a premium add-on

### Phase 4: Enterprise & Platform (Month 7+)
- **Studio** plan and **Enterprise** custom pricing
- **API access** for developers integrating Dramatix into their own tools
- **White-label** option for agencies and brands (custom watermark, branded export)
- Volume licensing for educational institutions

---

## Features Per Tier

| Feature | Free | Credit Packs | Creator Sub | Pro Sub | Studio/Enterprise |
|---------|------|-------------|-------------|---------|-------------------|
| Credits/mo | 3 | As purchased | 35 | 100 | 300+ |
| Models available | Spotlight | All (pay per tier) | Spotlight+Limelight | All | All + custom |
| Max segment duration | 30 sec | 120 sec | 90 sec | 120 sec | 180 sec |
| Max story length | 5 scenes | Unlimited | Unlimited | Unlimited | Unlimited |
| Aspect ratios | 9:16 | All | All | All | All |
| Export resolution | 720p | 1080p | 1080p | 1080p | 4K |
| Watermark | Yes | No (paid packs) | No | No | No (custom optional) |
| Cast library size | 5 chars | 20 chars | 50 chars | Unlimited | Unlimited |
| Subtitles (burn-in) | No | 0.5 credits/story | No | Yes | Yes |
| Multi-language dubbing | No | No | No | No | Included |
| Team workspaces | No | No | No | 3 seats | 10+ seats |
| Priority generation | No | No | Yes | Yes | Yes |
| API access | No | No | No | No | Yes |
| White-label | No | No | No | No | Yes |

---

## Revenue Projections (Conservative)

| Metric | M1-2 (Beta) | M3-4 (Launch) | M5-6 | M7-12 | End Year 1 |
|--------|------------|---------------|------|-------|------------|
| Registered users | 500 | 3,000 | 10,000 | 25,000 | 40,000 |
| Paying users (conversion) | 0 | 150 (5%) | 800 (8%) | 3,000 (12%) | 5,000 (12.5%) |
| Avg revenue/paying user/mo | — | $15 | $22 | $28 | $30 |
| **Monthly revenue** | **$0** | **$2,250** | **$17,600** | **$84,000** | **$150,000** |
| Est. monthly cost (infra + API) | $500 | $1,200 | $5,000 | $25,000 | $45,000 |
| **Gross margin** | — | **~47%** | **~72%** | **~70%** | **~70%** |

> Conservative assumptions: Cost/segment = $0.25 avg, free users generate 3 segments, paying users average 20 segments/mo. Margins lower at launch due to free tier and promo costs, improving as users upgrade to subscriptions and higher-tier packs.

---

## Cost Optimization Strategy

1. **Provider arbitrage**: Route Stage 2 to the cheapest provider meeting the quality threshold for the selected model tier. Maintain 2-3 active providers per tier for redundancy and cost leverage.
2. **Scene image caching**: If a scene image is reused across retries or similar segments, cache and avoid re-generation.
3. **Duration-based cost tracking**: Monitor actual video duration vs. credits consumed; adjust credit rules if average durations drift below thresholds.
4. **Bulk provider contracts**: Negotiate volume pricing with video model providers as usage scales (target: 30-50% discount at 10K+ segments/month).
5. **Free tier throttling**: Free tier generation uses lowest-priority queue, incentivizing upgrades without denying service.
6. **Credit expiry**: Unused free credits expire after 30 days. Purchased credits expire after 12 months. Subscription credits roll over per plan.
7. **CDN optimization**: Serve videos via CDN with adaptive bitrate; compress exports at lower tiers.

---

## Competitive Pricing Comparison

| Competitor | Model | Entry Price | Per-Video Cost | Dramatix Equivalent |
|------------|-------|-------------|---------------|---------------------|
| Runway Gen-3 | Credit + Sub | $12/mo | ~$0.20/sec | Spotlight at $0.59/30sec (~$0.02/sec) |
| Pika Labs | Credit-based | $10/mo | ~$0.15/sec | Spotlight at ~$0.02/sec |
| HeyGen (talking avatar) | Subscription | $29/mo | ~$0.50/min | Dramatix handles multi-character, not single avatar |
| Synthesia | Subscription | $29/mo | Included in plan | Dramatix generates full dialogue scenes, not just talking head |
| Kling AI | Credit-based | Pay-per-use | ~$0.10-0.50/gen | Comparable; Dramatix adds orchestration + continuity |
| Invideo AI | Subscription | $20/mo | Included | Text-to-video; Dramatix is character/dialogue-driven |

> **Dramatix positioning**: Priced below general-purpose video generators on a per-second basis for comparable quality, while offering unique value (multi-character dialogue, continuity, model abstraction) that no competitor bundles.

---

## Risks & Mitigations

| Risk | Impact | Mitigation |
|------|--------|------------|
| Video model API costs spike | Margin compression | Multi-provider strategy; pass-through pricing on Premiere tier; lock in annual provider contracts |
| Free tier cannibalizes paid | Low conversion | Strict 3-credit cap with watermark; make quality difference visible in upgrade prompts |
| Credit pack buyers don't repurchase | Revenue lumpiness | Subscriptions provide recurring baseline; credit expiry encourages regular use |
| Competitors undercut on price | Price war | Differentiate on unique features (character continuity, dialogue orchestration, model abstraction) rather than competing on price alone |
| High generation failure rate erodes trust | Churn | Stage-isolated retries at steep discount (0.2/0.5 credits); free retry credits for first 3 failures/month |
| Users perceive video quality as "not worth it" | Low WTP | Free tier demonstrates quality; user-selected model tiers let them choose cost/quality tradeoff |

---

## Summary
Dramatix's credit model is built for video economics: higher price points justified by higher production value. The tiered model system (Spotlight/Limelight/Premiere) lets users choose their cost/quality tradeoff, while subscriptions capture recurring revenue from power users. Margins start at 50-72% and improve with scale. The model aligns revenue with the real cost driver (video generation) while keeping the entry barrier low enough for individual creators to start for free.

---

## Subscription Lifecycle Management

### Payment Processing
- **Provider**: Stripe (Checkout + Billing) for credit packs and subscriptions. Apple/Google IAP for in-app mobile purchases per platform requirements.
- **Supported methods**: Credit/debit cards, Apple Pay, Google Pay, PayPal (Stripe).

### Plan Changes
| Scenario | Behavior |
|----------|----------|
| **Upgrade mid-cycle** | Immediate access to new features. Prorated credit top-up for the remaining billing period. New billing cycle starts at the higher rate next month. |
| **Downgrade mid-cycle** | Current benefits persist until end of billing period. Downgrade takes effect next cycle. Unused credits above new tier limit are frozen (usable, not lost). |
| **Cancel subscription** | Access continues until end of billing period. Remaining credits expire per plan rules (1-2 month rollover). Account reverts to free tier features. |
| **Switch from credit packs to subscription** | Purchased credits remain available and are consumed after subscription credits deplete. |

### Payment Failure & Dunning
1. Payment fails → retry after 3 days (Stripe Smart Retries)
2. Second failure → retry after 7 days + email notification
3. Third failure → subscription paused, premium features locked, existing credits remain usable
4. After 30 days of paused state → account reverts to free tier
5. Users can reactivate with updated payment method at any time

### Refund Policy
- **Credit packs**: Refundable within 14 days if fewer than 20% of credits consumed.
- **Subscriptions**: Prorated refund for unused days upon request, minus credits consumed beyond monthly allowance.
- **Generation failures**: Automatic credit refund for segments that fail all retry attempts. First 3 failures/month receive free retry credits.

### Credit Rollover & Expiry
| Credit Type | Expiry | Rollover |
|------------|--------|----------|
| Free tier credits | 30 days | No |
| Purchased credit packs | 12 months | N/A |
| Subscription monthly credits (Creator) | End of month + 30 days | 1 month |
| Subscription monthly credits (Pro/Studio) | End of month + 60 days | 2 months |
| Referral bonus credits | 90 days | No |

---

## Fraud & Abuse Prevention

| Vector | Risk | Mitigation |
|--------|------|------------|
| **Multi-account farming** | Users create multiple free accounts to farm 3-credit trials | Device fingerprinting (Firebase); email domain analysis; rate-limit account creation per IP/device; require phone verification for suspicious signups |
| **Referral abuse** | Fake referrals to accumulate bonus credits ("give 5, get 5") | Referral credits awarded only after referee completes their first full story generation; cap of 10 referral bonuses per account; monitor for circular referral patterns |
| **Card testing / payment fraud** | Stolen cards used to purchase credit packs | Stripe Radar for fraud scoring; 3D Secure for high-risk transactions; manual review for bulk pack purchases from new accounts |
| **Credit chargeback abuse** | User disputes charges after consuming credits | Stripe chargeback protection; account suspension on chargeback; credit consumption history used as evidence |
| **Promo code abuse** | Single-use promo codes shared publicly and redeemed en masse | Unique single-use codes tied to email; promo codes locked to account age (>7 days); per-campaign redemption caps |
| **API key abuse (Phase 3)** | Enterprise API keys leaked or abused | Rate limiting per API key; usage alerts; automatic key rotation; IP allowlisting for enterprise customers |
