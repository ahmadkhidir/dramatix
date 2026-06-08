"""PromptBuilder service — assembles Stage 1 and Stage 2 generation prompts.

Translates scene data, character profiles, continuity context, and
model-specific tokens into structured prompts that AI providers use
to generate scene images (Stage 1) and animated video (Stage 2).

Implements:
- build_stage1_prompt: scene setting + character visuals + mood → image prompt
- build_stage2_prompt: scene image + char refs + dialogue + voice + emotion → video prompt
- refine_on_retry: adjust prompt params based on failure reason

See F-006 (Prompt Engine) acceptance criteria.
See docs/Dramatix/architecture.md#core-components-pipeline for prompt structure.
"""

import uuid
from typing import Optional, Sequence

from app.models.character import Character
from app.models.scene import Scene
from app.services.reference_image_manager import SelectedRefs


# ---------------------------------------------------------------------------
# Model-specific token injection maps
# ---------------------------------------------------------------------------

# Tokens that improve results for each AI provider. These are injected into
# the final prompt string to guide model behavior without user awareness.
_MODEL_TOKENS: dict[str, dict[str, dict[str, str]]] = {
    "gemini": {
        "stage1": {
            "style": "cinematic lighting, professional photography, detailed environment",
            "quality": "high resolution, sharp focus, 8K",
            "negative": "blurry, low quality, deformed faces, extra limbs, watermark, text",
        },
        "stage2": {
            "style": (
                "cinematic camera movement, natural character animation, "
                "smooth lip-sync, expressive performances"
            ),
            "quality": "high resolution, smooth motion, 24fps, professional lighting",
            "negative": (
                "jittery, unnatural movement, robotic, uncanny valley, "
                "morphing artifacts, static background glitches"
            ),
        },
    },
    "veo": {
        "stage2": {
            "style": "cinematic depth of field, expressive character animation",
            "quality": "smooth motion, consistent lighting, 24fps",
            "negative": "jittery, morphing, inconsistent character appearance",
        },
    },
    "kling": {
        "stage1": {
            "style": "dramatic lighting, detailed environment",
            "quality": "high resolution, sharp focus",
            "negative": "blurry, deformed faces, extra limbs",
        },
        "stage2": {
            "style": "dynamic camera movement, expressive animation",
            "quality": "smooth motion, consistent characters, 24fps",
            "negative": "static, robotic, morphing, inconsistent characters",
        },
    },
    "sora": {
        "stage2": {
            "style": "cinematic composition, expressive characters",
            "quality": "fluid motion, consistent lighting, 24fps",
            "negative": "static, robotic, inconsistent appearance",
        },
    },
}


# Default tokens when no provider-specific map exists
_DEFAULT_TOKENS: dict[str, dict[str, str]] = {
    "stage1": {
        "style": "cinematic lighting, professional composition",
        "quality": "high resolution, sharp focus",
        "negative": "blurry, low quality, deformed faces, watermark",
    },
    "stage2": {
        "style": "cinematic camera movement, natural animation",
        "quality": "high resolution, smooth motion, professional lighting",
        "negative": "jittery, unnatural, robotic, morphing artifacts",
    },
}


# ---------------------------------------------------------------------------
# Prompt template constants
# ---------------------------------------------------------------------------

# Preset prompt templates exposed via the Prompt Wizard for non-technical users.
PROMPT_TEMPLATES: list[dict] = [
    {
        "id": "balanced",
        "name": "Balanced",
        "description": "A balanced mix of visual detail and performance direction.",
        "stage1_intensity": "medium",
        "stage2_intensity": "medium",
    },
    {
        "id": "visual_focus",
        "name": "Visual Focus",
        "description": "Emphasizes rich environmental detail and cinematic visuals.",
        "stage1_intensity": "high",
        "stage2_intensity": "low",
    },
    {
        "id": "performance_focus",
        "name": "Performance Focus",
        "description": "Emphasizes expressive character animation and nuanced acting.",
        "stage1_intensity": "low",
        "stage2_intensity": "high",
    },
    {
        "id": "fast",
        "name": "Quick & Simple",
        "description": "Minimal prompt style for faster generation. Good for drafts.",
        "stage1_intensity": "minimal",
        "stage2_intensity": "minimal",
    },
    {
        "id": "cinematic",
        "name": "Cinematic",
        "description": "Full cinematic direction with rich scene descriptions and acting notes.",
        "stage1_intensity": "high",
        "stage2_intensity": "high",
    },
]

# Emotional-context to performance direction mapping
_EMOTION_PERFORMANCE_MAP: dict[str, str] = {
    "neutral": "Speak naturally with a calm, even tone.",
    "angry": "Deliver with intensity and sharp emphasis. Body tense, voice raised.",
    "sad": "Speak softly with a wavering voice. Shoulders slumped, gaze lowered.",
    "joyful": "Deliver with energy and a bright smile. Bouncy body language.",
    "scared": "Speak with a trembling voice. Wide eyes, defensive posture.",
    "sarcastic": "Deliver with a dry tone and a smirk. Exaggerated hand gestures.",
    "surprised": "Wide eyes, sharp intake of breath. React quickly.",
    "thoughtful": "Speak slowly with pauses. Gaze distant, hand on chin.",
    "tense": "Speak through clenched teeth. Body rigid, darting eyes.",
    "playful": "Deliver with a light, teasing tone. Grinning, animated gestures.",
    "serious": "Speak with gravity and direct eye contact. Minimal movement.",
    "amused": "Chuckle mid-sentence. Playful smirk, relaxed body language.",
    "confused": "Speak with hesitation and a furrowed brow. Tilted head.",
    "dismissive": "Deliver with a wave of the hand and an eye roll. Turn away.",
    "pleading": "Speak with urgency and desperation. Reaching hands, wide eyes.",
}


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------


class PromptBuilder:
    """Assembles Stage 1 (scene image) and Stage 2 (video) generation prompts.

    Translates structured scene, character, and continuity data into
    provider-ready prompt strings and structured parameter dicts.

    All methods are static/sync — no database or network access. The
    service is a pure translation layer. Continuity context is provided
    as input, not fetched internally.
    """

    # ------------------------------------------------------------------
    # Stage 1: Scene Image Prompt
    # ------------------------------------------------------------------

    @staticmethod
    def build_stage1_prompt(
        scene: Scene,
        characters: Sequence[Character],
        *,
        model_label: str = "Spotlight",
        provider: str = "gemini",
        continuity_context: Optional[dict] = None,
        template_id: str = "balanced",
        aspect_ratio: str = "9:16",
        genre: Optional[str] = None,
        audience: Optional[str] = None,
        dialogue_style: Optional[str] = None,
    ) -> dict:
        """Build a Stage 1 prompt: scene setting + character visuals + mood.

        Args:
            scene: The scene to generate an image for.
            characters: All characters in the story's cast.
            model_label: User-facing model tier (Spotlight/Limelight/Premiere).
            provider: The AI provider (gemini, kling, veo, sora).
            continuity_context: Optional continuity context from ContinuityStateManager.
            template_id: Prompt template preset (balanced/visual_focus/performance_focus/fast/cinematic).
            aspect_ratio: Output video aspect ratio (9:16, 16:9, 1:1).
            genre: Story genre for tonal guidance.
            audience: Target audience for content guidance.
            dialogue_style: Overall dialogue style for scene tone.

        Returns:
            A dict with keys:
                - prompt_text: The final prompt string to send to the model.
                - parameters: Structured breakdown of prompt components.
                - provider: The target AI provider.
                - model_label: The user-facing model tier.
                - reference_count: Expected number of reference images.
        """
        template = _find_template(template_id)

        # Build setting description
        setting_text = _describe_setting(scene.setting or {})
        mood_text = scene.mood or ""
        scene_title = scene.title or f"Scene {scene.index + 1}"

        # Build character visual descriptions
        present_ids = {
            uid if isinstance(uid, uuid.UUID) else uuid.UUID(uid)
            for uid in (scene.characters_present or [])
        }
        char_map = {c.character_id: c for c in characters}
        present_chars = [char_map[cid] for cid in present_ids if cid in char_map]

        character_visuals = []
        for ch in present_chars:
            visual_block = _build_character_visual_token(ch)
            if visual_block:
                character_visuals.append(visual_block)

        # Continuity anchoring
        continuity_text = ""
        if continuity_context:
            prev = continuity_context.get("previous_scene", {})
            if prev:
                prev_summary = prev.get("summary", "")
                prev_emotion = prev.get("emotional_state", "")
                if prev_summary or prev_emotion:
                    parts = []
                    if prev_summary:
                        parts.append(f"Previous scene: {prev_summary}")
                    if prev_emotion:
                        parts.append(f"Previous mood: {prev_emotion}")
                    continuity_text = ". ".join(parts)

        # Assemble the prompt based on template intensity
        prompt_components = _assemble_stage1_components(
            template=template,
            scene_title=scene_title,
            setting_text=setting_text,
            mood_text=mood_text,
            character_visuals=character_visuals,
            continuity_text=continuity_text,
            genre=genre,
            audience=audience,
            dialogue_style=dialogue_style,
        )

        # Inject model-specific tokens
        tokens = _get_model_tokens(provider, "stage1")
        style = tokens["style"]
        quality = tokens["quality"]
        negative = tokens["negative"]

        # Build the final prompt text
        sections = [
            prompt_components["core"],
            f"Visual style: {style}.",
            f"Technical: {quality}.",
        ]

        if continuity_text:
            sections.append(continuity_text)

        # Adjust for aspect ratio
        aspect_hints = {
            "9:16": "vertical (portrait) composition, 9:16 aspect ratio",
            "16:9": "horizontal (landscape) composition, 16:9 aspect ratio",
            "1:1": "square composition, 1:1 aspect ratio",
        }
        ar_hint = aspect_hints.get(aspect_ratio, "16:9 aspect ratio")
        sections.append(f"Compose for {ar_hint}.")

        prompt_text = " ".join(sections)

        return {
            "prompt_text": prompt_text,
            "negative_prompt": negative,
            "parameters": prompt_components,
            "provider": provider,
            "model_label": model_label,
            "reference_count": len(present_chars),
        }

    # ------------------------------------------------------------------
    # Stage 2: Video Generation Prompt
    # ------------------------------------------------------------------

    @staticmethod
    def build_stage2_prompt(
        scene: Scene,
        selected_refs: SelectedRefs,
        *,
        model_label: str = "Spotlight",
        provider: str = "gemini",
        continuity_context: Optional[dict] = None,
        template_id: str = "balanced",
        aspect_ratio: str = "9:16",
        genre: Optional[str] = None,
        dialogue_style: Optional[str] = None,
    ) -> dict:
        """Build a Stage 2 prompt: scene image + char refs + dialogue + voice + emotion.

        Args:
            scene: The scene to generate video for.
            selected_refs: Selected reference images from ReferenceImageManager.
            model_label: User-facing model tier.
            provider: The AI provider.
            continuity_context: Optional continuity context.
            template_id: Prompt template preset.
            aspect_ratio: Output video aspect ratio.
            genre: Story genre.
            dialogue_style: Overall dialogue style.

        Returns:
            A dict with keys:
                - prompt_text: The final prompt string.
                - parameters: Structured breakdown.
                - dialogue_direction: Per-line performance directions.
                - provider: Target AI provider.
                - model_label: User-facing model tier.
        """
        template = _find_template(template_id)

        # Scene image anchor (Stage 1 output)
        scene_image_anchor = (
            "A reference scene image is provided as the visual anchor."
            if selected_refs.scene_image_url
            else "No scene image anchor available."
        )

        # Character presence
        char_present_names = []
        for ch, _ in selected_refs.character_refs:
            char_present_names.append(ch.name)

        # Build dialogue-driven performance directions
        dialogue = scene.dialogue_script or []
        dialogue_directions = _build_dialogue_directions(dialogue)

        # Emotional context
        emotional_context = ""
        if continuity_context:
            prev = continuity_context.get("previous_scene", {})
            curr = continuity_context.get("current_scene", {})
            if curr:
                emotional_context = f"Scene mood: {curr.get('setting', 'various')}."

        # Voice attributes for characters in the scene
        voice_directions = []
        for ch, _ in selected_refs.character_refs:
            voice_block = _build_voice_performance_token(ch)
            if voice_block:
                voice_directions.append(voice_block)

        # Stage directions (actions, transitions)
        actions = scene.actions or []
        transition_in = scene.transition_in or ""
        transition_out = scene.transition_out or ""

        # Assemble prompt components
        prompt_components = _assemble_stage2_components(
            template=template,
            scene_image_anchor=scene_image_anchor,
            char_present_names=char_present_names,
            dialogue_directions=dialogue_directions,
            voice_directions=voice_directions,
            emotional_context=emotional_context,
            setting_text=_describe_setting(scene.setting or {}),
            mood_text=scene.mood or "",
            actions=actions,
            transition_in=transition_in,
            transition_out=transition_out,
            genre=genre,
            dialogue_style=dialogue_style,
        )

        # Model-specific tokens
        tokens = _get_model_tokens(provider, "stage2")
        style = tokens["style"]
        quality = tokens["quality"]
        negative = tokens["negative"]

        # Build final prompt text
        sections = [
            prompt_components["core"],
            f"Video style: {style}.",
            f"Technical: {quality}.",
        ]

        if voice_directions:
            sections.append(" ".join(voice_directions))

        if emotional_context:
            sections.append(emotional_context)

        # Aspect ratio hint
        aspect_hints = {
            "9:16": "vertical (portrait) format, 9:16",
            "16:9": "horizontal (landscape) format, 16:9",
            "1:1": "square format, 1:1",
        }
        ar_hint = aspect_hints.get(aspect_ratio, "16:9 format")
        sections.append(f"Render in {ar_hint}.")

        prompt_text = " ".join(sections)

        return {
            "prompt_text": prompt_text,
            "negative_prompt": negative,
            "parameters": prompt_components,
            "dialogue_direction": dialogue_directions,
            "provider": provider,
            "model_label": model_label,
        }

    # ------------------------------------------------------------------
    # Retry refinement
    # ------------------------------------------------------------------

    @staticmethod
    def refine_on_retry(
        original_prompt: dict,
        failure_reason: str,
        attempt_number: int,
    ) -> dict:
        """Adjust prompt parameters based on failure reason for retry.

        Incrementally modifies the prompt to improve results on retry.
        Different strategies are used for different failure categories.

        Args:
            original_prompt: The prompt dict returned by build_stage1_prompt
                or build_stage2_prompt that produced the failed result.
            failure_reason: Human-readable or machine-readable description
                of why the generation failed or was unsatisfactory.
            attempt_number: Which retry attempt this is (1 = first retry).

        Returns:
            A modified prompt dict with refined parameters.
        """
        refined = dict(original_prompt)  # shallow copy

        reason_lower = failure_reason.lower()

        # Determine what to adjust
        if any(kw in reason_lower for kw in ("face", "appearance", "visual", "character", "deformed")):
            refined["adjustment"] = "character_detail_enhanced"
            refined["parameters"] = dict(original_prompt.get("parameters", {}))
            refined["parameters"]["character_emphasis"] = "high"

            # Add more specific character guidance
            if "prompt_text" in refined:
                refined["prompt_text"] = (
                    f"{refined['prompt_text']} "
                    f"Ensure character appearances match their descriptions exactly. "
                    f"Pay extra attention to facial features and body proportions."
                )

        elif any(kw in reason_lower for kw in ("blur", "resolution", "quality", "low resolution")):
            refined["adjustment"] = "quality_boosted"
            refined["parameters"] = dict(original_prompt.get("parameters", {}))
            refined["parameters"]["quality_emphasis"] = "maximum"

        elif any(kw in reason_lower for kw in ("dialogue", "lip", "sync", "audio", "speech")):
            refined["adjustment"] = "dialogue_emphasis"
            refined["parameters"] = dict(original_prompt.get("parameters", {}))
            refined["parameters"]["dialogue_emphasis"] = "high"

            if "prompt_text" in refined:
                refined["prompt_text"] = (
                    f"{refined['prompt_text']} "
                    f"Ensure clear lip-sync with dialogue. Characters' mouths "
                    f"must match the spoken words precisely."
                )

        elif any(kw in reason_lower for kw in ("emotion", "expression", "performance", "acting")):
            refined["adjustment"] = "performance_enhanced"
            refined["parameters"] = dict(original_prompt.get("parameters", {}))
            refined["parameters"]["performance_emphasis"] = "high"

            if "prompt_text" in refined:
                refined["prompt_text"] = (
                    f"{refined['prompt_text']} "
                    f"Emphasize natural, expressive character performances. "
                    f"Match facial expressions to the emotional context."
                )

        else:
            # Unknown failure — generic improvement
            refined["adjustment"] = "generic_improvement"
            if "prompt_text" in refined:
                refined["prompt_text"] = (
                    f"{refined['prompt_text']} "
                    f"Regenerate with improved quality and consistency."
                )

        # Track retry metadata
        refined["retry_attempt"] = attempt_number
        refined["failure_reason"] = failure_reason

        return refined

    # ------------------------------------------------------------------
    # Model token injection
    # ------------------------------------------------------------------

    @staticmethod
    def inject_model_tokens(
        prompt_text: str,
        provider: str,
        stage: str,
    ) -> str:
        """Inject provider-specific tokens into a prompt string.

        Args:
            prompt_text: The base prompt text.
            provider: The AI provider (gemini, kling, veo, sora).
            stage: "stage1" or "stage2".

        Returns:
            The prompt text with provider-specific tokens appended.
        """
        tokens = _get_model_tokens(provider, stage)
        style = tokens["style"]
        quality = tokens["quality"]

        return f"{prompt_text} {style}. {quality}."


# ---------------------------------------------------------------------------
# Internal helpers — Character token building
# ---------------------------------------------------------------------------


def _build_character_visual_token(character: Character) -> str:
    """Build a visual description token from a character's attributes.

    Args:
        character: The Character model with visual_attributes dict.

    Returns:
        A formatted description string for use in image prompts.
    """
    vis = character.visual_attributes or {}
    if not vis:
        return f"Character '{character.name}': standard appearance."

    parts = [f"Character '{character.name}'"]

    if vis.get("appearance"):
        parts.append(f"looks like: {vis['appearance']}")
    elif vis.get("age") or vis.get("build") or vis.get("hair"):
        # Structured visual attributes
        attrs = []
        if vis.get("age"):
            attrs.append(f"age: {vis['age']}")
        if vis.get("build"):
            attrs.append(f"build: {vis['build']}")
        if vis.get("hair"):
            attrs.append(f"hair: {vis['hair']}")
        if vis.get("eyes"):
            attrs.append(f"eyes: {vis['eyes']}")
        if attrs:
            parts.append(f"has {', '.join(attrs)}")
        else:
            parts.append("standard appearance")

    if vis.get("style"):
        parts.append(f"wearing: {vis['style']}")

    if vis.get("body_language"):
        parts.append(f"body language: {vis['body_language']}")

    return ". ".join(parts) + "."


def _build_voice_performance_token(character: Character) -> str:
    """Build a voice and performance direction token.

    Args:
        character: The Character model with voice_attributes dict.

    Returns:
        A formatted description for video/performance prompts.
    """
    voice = character.voice_attributes or {}

    parts = [f"Character '{character.name}' speaks with"]

    if voice.get("tone"):
        parts.append(f"a {voice['tone']} tone")

    if voice.get("accent"):
        parts.append(f"a {voice['accent']} accent")

    if voice.get("pitch"):
        parts.append(f"at a {voice['pitch']} pitch")

    if voice.get("pace"):
        parts.append(f"at a {voice['pace']} pace")

    # Personality traits can inform performance
    traits = character.personality_traits or []
    if traits and len(traits) >= 1:
        traits_str = ", ".join(traits[:3])
        parts.append(f"(personality: {traits_str})")

    # Speech patterns
    speech = character.speech_patterns or {}
    if speech.get("style"):
        parts.append(f"in a {speech['style']} style")

    return ". ".join(parts) + "."


# ---------------------------------------------------------------------------
# Internal helpers — Dialogue directions
# ---------------------------------------------------------------------------


def _build_dialogue_directions(dialogue: list) -> list[dict]:
    """Build per-line performance direction annotations from dialogue script.

    Maps each dialogue line's emotion to a performance direction and
    returns a structured list for use in the Stage 2 prompt.

    Args:
        dialogue: The dialogue_script list from the Scene model.

    Returns:
        A list of dicts with keys: speaker_id, line_preview, emotion, direction.
    """
    directions = []
    for i, line in enumerate(dialogue):
        emotion = line.get("emotion", "neutral")
        speaker_id = str(line.get("speaker_id", ""))
        line_text = line.get("line_text", "")[:80]  # Truncate for prompt brevity
        intensity = line.get("intensity", "medium")

        direction = _EMOTION_PERFORMANCE_MAP.get(
            emotion,
            "Speak naturally with a conversational tone.",
        )

        # Adjust for intensity
        if intensity == "high":
            direction += " Deliver with heightened intensity."
        elif intensity == "low":
            direction += " Deliver with subtle, understated energy."

        directions.append({
            "line_index": i,
            "speaker_id": speaker_id,
            "line_preview": line_text,
            "emotion": emotion,
            "direction": direction,
        })

    return directions


# ---------------------------------------------------------------------------
# Internal helpers — Prompt assembly
# ---------------------------------------------------------------------------


def _assemble_stage1_components(
    template: dict,
    scene_title: str,
    setting_text: str,
    mood_text: str,
    character_visuals: list[str],
    continuity_text: str,
    genre: Optional[str],
    audience: Optional[str],
    dialogue_style: Optional[str],
) -> dict:
    """Assemble prompt component dicts based on template intensity.

    Args:
        template: The template preset dict.
        scene_title: Scene title or index label.
        setting_text: Location/mood description.
        mood_text: Emotional tone.
        character_visuals: Visual description strings for characters present.
        continuity_text: Continuity anchoring text.
        genre: Story genre.
        audience: Target audience.
        dialogue_style: Dialogue style label.

    Returns:
        Dict of prompt component breakdowns.
    """
    intensity = template.get("stage1_intensity", "medium")

    components: dict = {
        "scene_title": scene_title,
        "setting": setting_text,
        "mood": mood_text,
        "character_visuals": character_visuals,
        "continuity": continuity_text,
        "genre": genre,
        "audience": audience,
        "dialogue_style": dialogue_style,
        "template_id": template["id"],
        "intensity": intensity,
    }

    if intensity == "minimal":
        core_parts = [f"Scene: {setting_text}."]
        if character_visuals:
            core_parts.append(" ".join(character_visuals))
        if mood_text:
            core_parts.append(f"Mood: {mood_text}.")
        components["core"] = " ".join(core_parts)

    elif intensity == "low":
        core_parts = [
            f"Generate a scene image for '{scene_title}'.",
            f"Setting: {setting_text}.",
        ]
        if mood_text:
            core_parts.append(f"Mood: {mood_text}.")
        if character_visuals:
            core_parts.append(" ".join(character_visuals))
        components["core"] = " ".join(core_parts)

    elif intensity == "high":
        core_parts = [
            f"A cinematic scene titled '{scene_title}'.",
            f"Location and atmosphere: {setting_text}.",
        ]
        if mood_text:
            core_parts.append(f"The emotional tone is {mood_text}.")
        if genre:
            core_parts.append(f"This is a {genre} scene.")
        if dialogue_style:
            style_labels = {
                "casual_banter": "casual, conversational",
                "dramatic": "emotionally charged and dramatic",
                "comedic": "lighthearted and humorous",
                "formal": "stiff and proper",
                "tense": "tense and suspenseful",
                "heartfelt": "warm and sincere",
                "educational": "clear and instructive",
            }
            style_text = style_labels.get(dialogue_style, dialogue_style)
            core_parts.append(f"The dialogue is {style_text}.")
        if character_visuals:
            core_parts.append(" ".join(character_visuals))
        if audience:
            core_parts.append(f"Suitable for {audience} audience.")
        components["core"] = " ".join(core_parts)

    else:  # medium (default)
        core_parts = [
            f"Generate a scene image for '{scene_title}'.",
            f"Setting: {setting_text}.",
        ]
        if mood_text:
            core_parts.append(f"Mood: {mood_text}.")
        if character_visuals:
            core_parts.append(" ".join(character_visuals))
        if genre:
            core_parts.append(f"Genre: {genre}.")
        components["core"] = " ".join(core_parts)

    return components


def _assemble_stage2_components(
    template: dict,
    scene_image_anchor: str,
    char_present_names: list[str],
    dialogue_directions: list[dict],
    voice_directions: list[str],
    emotional_context: str,
    setting_text: str,
    mood_text: str,
    actions: list,
    transition_in: str,
    transition_out: str,
    genre: Optional[str],
    dialogue_style: Optional[str],
) -> dict:
    """Assemble Stage 2 prompt components based on template intensity.

    Args:
        template: The template preset dict.
        scene_image_anchor: Description of available scene image.
        char_present_names: Names of characters in the scene.
        dialogue_directions: Per-line performance directions.
        voice_directions: Voice attribute descriptions.
        emotional_context: Mood/setting for the scene.
        setting_text: Location/mood description.
        mood_text: Emotional tone.
        actions: Stage action descriptions.
        transition_in: Opening transition.
        transition_out: Closing transition.
        genre: Story genre.
        dialogue_style: Dialogue style label.

    Returns:
        Dict of prompt component breakdowns.
    """
    intensity = template.get("stage2_intensity", "medium")

    components: dict = {
        "scene_image_anchor": scene_image_anchor,
        "characters_present": char_present_names,
        "dialogue_directions": dialogue_directions,
        "voice_directions": voice_directions,
        "emotional_context": emotional_context,
        "setting": setting_text,
        "mood": mood_text,
        "actions": actions,
        "transition_in": transition_in,
        "transition_out": transition_out,
        "genre": genre,
        "dialogue_style": dialogue_style,
        "template_id": template["id"],
        "intensity": intensity,
    }

    if intensity == "minimal":
        parts = [
            f"Generate a video of a dialogue scene in {setting_text}.",
            f"Characters: {', '.join(char_present_names) if char_present_names else 'none'}.",
            scene_image_anchor,
        ]
        components["core"] = " ".join(parts)

    elif intensity == "high":
        parts = [
            f"A dialogue-driven video scene set in {setting_text}.",
            scene_image_anchor,
        ]
        if char_present_names:
            parts.append(
                f"Characters present: {', '.join(char_present_names)}. "
                f"Each character should be visually consistent with their "
                f"reference image and description."
            )
        if mood_text:
            parts.append(f"The emotional tone is {mood_text}.")
        if transition_in:
            parts.append(f"Open with: {transition_in}.")
        if actions:
            action_text = "; ".join(str(a) for a in actions)
            parts.append(f"Stage actions: {action_text}.")
        if dialogue_directions:
            dir_texts = []
            for d in dialogue_directions[:5]:  # Limit for prompt brevity
                dir_texts.append(
                    f"Line {d['line_index'] + 1}: {d['direction']}"
                )
            parts.append("Performance directions: " + " ".join(dir_texts))
        if transition_out:
            parts.append(f"End with: {transition_out}.")
        components["core"] = " ".join(parts)

    else:  # medium
        parts = [
            f"Generate a video scene in {setting_text}.",
            scene_image_anchor,
        ]
        if char_present_names:
            parts.append(
                f"Characters: {', '.join(char_present_names)}."
            )
        if mood_text:
            parts.append(f"Mood: {mood_text}.")
        components["core"] = " ".join(parts)

    return components


# ---------------------------------------------------------------------------
# Internal helpers — Misc
# ---------------------------------------------------------------------------


def _describe_setting(setting: dict) -> str:
    """Build a concise location/mood description from a setting dict.

    Args:
        setting: A dict with location, time_of_day, lighting, atmosphere keys.

    Returns:
        A human-readable description string.
    """
    parts = []
    if setting.get("location"):
        parts.append(setting["location"])
    if setting.get("time_of_day"):
        parts.append(setting["time_of_day"])
    if setting.get("lighting"):
        parts.append(f"{setting['lighting']} lighting")
    if setting.get("atmosphere"):
        parts.append(f"{setting['atmosphere']} atmosphere")
    if not parts:
        parts.append("an unspecified location")
    return ", ".join(parts)


def _get_model_tokens(provider: str, stage: str) -> dict[str, str]:
    """Get model-specific injection tokens for a provider and stage.

    Args:
        provider: Lowercase provider name (gemini, kling, veo, sora).
        stage: "stage1" or "stage2".

    Returns:
        Dict with style, quality, negative keys.
    """
    provider_tokens = _MODEL_TOKENS.get(provider.lower(), {})
    stage_tokens = provider_tokens.get(stage, _DEFAULT_TOKENS.get(stage, {}))
    return {
        "style": stage_tokens.get("style", ""),
        "quality": stage_tokens.get("quality", ""),
        "negative": stage_tokens.get("negative", "blurry, low quality"),
    }


def _find_template(template_id: str) -> dict:
    """Find a template preset by ID, falling back to 'balanced'.

    Args:
        template_id: The template identifier.

    Returns:
        The matching template dict, or the 'balanced' template.
    """
    for t in PROMPT_TEMPLATES:
        if t["id"] == template_id:
            return t
    return PROMPT_TEMPLATES[0]  # fallback to balanced
