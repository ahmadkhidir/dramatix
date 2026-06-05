# Dramatix Features

## Overview
Dramatix generates dialogue-driven video stories where characters — not a narrator — carry the story through conversation and performance. A **two-stage pipeline** (scene image generation → unified video generation) works within real model constraints to produce synchronized video, audio, and character animation. Creative effort shifts from production to directing characters and shaping their interactions.

> See [Architecture](architecture.md) for the full pipeline design, reference image rules, and continuity chain.

## Core Features

### Story Input & Character Definition
- **Premise Input**: Provide a story concept, genre, and intended audience. The system plans a dialogue-driven narrative arc.
- **Character Creation**: Define each character with:
  - **Visual attributes**: Appearance, age, style, clothing, reference images for consistency
  - **Voice attributes**: Tone, accent, pitch, speaking pace, emotional range
  - **Personality traits**: Temperament, mannerisms, speech patterns, relationship to other characters
  - **MVP limit**: 1-4 characters per story. Lifted to unlimited in Phase 2 with the cast library launch.
- **Auto-Character Generation**: Let the system generate a cast when users provide only a premise — characters are created with coherent relationships and complementary personalities.
- **Scene Planning**: Define scene settings (location, time of day, mood) manually, or let the Scene Planner auto-segment your story based on location changes, character entrances/exits, and dialogue beats. Auto-generated scene plans are fully editable — reorder, split, merge, or add scenes as needed.
- **Dialogue Tone & Style**: Set the overall conversational style — casual banter, dramatic confrontation, comedic timing, formal debate, etc.

### Structured Prompt Engine
- **Character Attribute Profiles**: Each character's visual, voice, and behavioral attributes are compiled into a structured prompt profile that anchors generation across all scenes.
- **Scene Transition Context**: Every generation pass includes context from the previous scene and cues for the next — what characters are doing, feeling, and where they are — to ensure seamless continuity.
- **Reference Image Strategy**: The system manages reference images within model limits (max 3):
  - **Scene Image** (1 ref): A generated still that captures all characters, setting, and spatial layout — serves as the primary visual anchor.
  - **Priority Character Refs** (up to 2): The speaking character and the character they're addressing. In group scenes (3+ characters), only the 2 most relevant characters are referenced; the rest exist in the scene image.
  - **Adaptive Selection**: References shift dynamically per segment — when a different character speaks, their reference swaps in.
- **Pacing Controls**: Per-scene controls for dialogue speed, pause duration, and scene length to shape rhythm and dramatic timing.
- **Prompt Wizards & Templates**: Guided forms for non-technical users — fill in character details and scene description, and the system builds the structured prompt automatically.

### Model Abstraction Layer
- **Model Selection (Spotlight, Limelight, etc.)**: Users choose from abstracted model options without seeing the underlying vendor. Each model is described by its strengths (e.g., "Balanced quality and speed," "Best for expressive faces," "Best cinematic quality").
- **Automatic Model Routing**: The system can recommend or auto-select a model based on the story's requirements — fast-paced dialogue vs. emotional close-ups.
- **Vendor Independence**: Switching providers (e.g., Kling to Veo) happens under the hood without changing the user experience or prompt structure.

### Two-Stage Video Generation
- **Stage 1 — Scene Image Generation**: An image model generates a single scene frame showing all characters, setting, lighting, and spatial relationships. This collates the full visual context into one reference image, regardless of cast size.
- **Stage 2 — Unified Video Generation**: A video model receives the scene image + up to 2 character reference images + dialogue + context — and produces the final animated segment with synchronized audio, lip-sync, and emotional performance in one pass.
- **Segment-Based Workflow**: Stories are broken into scenes/segments. Each segment runs through both stages independently with continuity context to form a cohesive whole.
- **Multi-Character Rendering**: Scenes with two or more characters are rendered with proper spatial placement, eye contact, and turn-taking dynamics — the scene image establishes positioning, character refs drive focus and animation quality.
- **Emotional Performance**: Characters express emotions visually (facial expressions, body language) and vocally (tone shifts, pacing changes) aligned with dialogue content.
- **Adaptive Reference Handling**: The system automatically adjusts which reference images to pass based on the segment (see [Architecture](architecture.md) for full rules):
  - 0 characters → scene image only (establishing shot)
  - 1 character → scene image + 1 char ref (monologue)
  - 2 characters → scene image + 2 char refs (dialogue)
  - 3+ characters → scene image + speaker + listener (group scene)

### Dialogue-Driven Continuity
- **Character State Memory**: Tracks each character's emotional state, physical position, and relationship dynamics across scenes to avoid jarring shifts.
- **Scene-to-Scene Bridging**: Each generation receives structured context — "Previously, [Character A] was angry at [Character B] and stormed out. Now they meet again at a café."
- **Voice & Visual Consistency**: Characters look and sound the same across all scenes using the attribute profiles and reference images defined at setup.
- **Emotional Arc Tracking**: The system maps the intended emotional journey (tension rise, resolution, etc.) and ensures dialogue and performance follow that arc.

### User Control & Feedback
- **Regenerate Per Segment**: If a scene doesn't land, regenerate just that segment — not the entire story.
- **Mid-Story Adjustments**: Modify character attributes, scene settings, or dialogue direction between segments without breaking continuity.
- **Dialogue Revision**: Edit generated dialogue lines before final rendering — the system adapts performance to match revised lines.
- **Scene Reordering**: Drag-and-drop to rearrange scenes; continuity context auto-updates.
- **Preview Mode**: Watch generated segments immediately with playback controls.

## Advanced Features

### Multi-Language Character Dubbing
- Generate the same scene with characters speaking different languages while preserving voice characteristics, emotional tone, and lip-sync accuracy.
- Support for 50+ languages at launch, expanding to 160+.

### Character Cast Library
- Save character profiles as reusable "cast members" — define them once, use them across unlimited stories.
- Cast sharing between users for collaborative or community-driven storytelling.
- Auto-casting: the system suggests compatible characters from your library based on story premise.

### Branching Dialogue & Interactive Stories
- Define dialogue choice points where a character's response changes the story direction.
- Generate multiple scene branches from a single decision point.
- Viewer-facing interactive mode: audiences choose dialogue paths (for educational or entertainment use).

### Export & Distribution
- **Format Options**: Export in aspect ratios optimized for TikTok/Reels (9:16), YouTube (16:9), and Square (1:1).
- **Direct Platform Sharing**: One-click publish to major social platforms.
- **Download**: Full video files, individual segments, or audio-only extracts.
- **Subtitles**: Auto-generated and editable, with burn-in and SRT file options.

### Collaboration
- **Team Workspaces**: Invite collaborators to co-create stories, share character libraries, and review scenes.
- **Role-Based Access**: Owner, editor, and viewer roles with appropriate permissions.
- **Comment & Review**: Leave timestamped feedback on specific scenes or dialogue lines.

## User Benefits
- **Performance Over Narration**: Character-driven stories feel alive — like watching a show, not listening to a reading.
- **Single-Click Video**: No compositing, no separate audio track, no manual syncing. One generation pass produces the final video.
- **Creative Direction, Not Production**: Users direct characters and shape dialogue — the system handles the heavy lifting of animation, voice, and continuity.
- **Speed**: From premise to watchable video scene in minutes.
- **Consistency Without Expertise**: Structured prompts and reference images maintain quality without requiring prompt engineering skills.
