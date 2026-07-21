---
name: seedance-clean
description: >-
  Create, revise, or diagnose production-ready Seedance 2.0 prompts for text-to-video, image-to-video, multimodal reference, editing, and extension. Use whenever the user explicitly mentions Seedance, Seedance 2.0, 豆包 Seedance, “Seedance 提示词”, Seedance asset tags such as @Image/@Video/@Audio, or asks for Seedance-specific prompting guidance. Do not use for generic cinematic shots, storyboards, or prompts for another named video model unless Seedance is already established as the active target.
compatibility: Requires no executable dependencies. Current capability claims must be checked against references/capability-boundaries.md and the user's visible Seedance interface.
metadata:
  version: "1.0.0"
  category: aiveo-video-prompting
---

# Seedance Clean

Turn a creative brief into a clear Seedance 2.0 instruction while keeping references, timing, continuity, camera, and audio proportional to the task. The result should be easy to paste, easy to revise, and honest about model limits.

## Load Only What The Task Needs

- Read [references/capability-boundaries.md](references/capability-boundaries.md) before stating model limits, input counts, duration, editing features, or reliability claims.
- Read [references/prompt-patterns.md](references/prompt-patterns.md) when drafting, restructuring, or diagnosing a prompt.
- If the user asks to save, archive, approve, or reuse the result in the AIVEO/AIGC library, finish the prompt first and then invoke `aiveo-aigc-neat-freak` to capture the exact result. Capture is not approval.

## Choose The Response Mode

Identify the primary request before writing:

1. **Write**: create a new generation, edit, or extension prompt.
2. **Revise**: preserve the user's intent while making an existing prompt clearer and more controllable.
3. **Diagnose**: explain likely ambiguity, conflict, or over-specification, then offer a corrected version.
4. **Teach**: answer Seedance prompting questions with principles and a compact example; do not force a prompt-only response.

The description above defines the trigger boundary; after activation, keep the work scoped to the established Seedance target.

## Build The Minimum Useful Brief

Extract what is already known instead of interviewing the user again:

- generation mode: text, image, mixed references, edit, or extension;
- subject, location, visible action, and desired ending state;
- duration or beat timing only when it matters;
- supplied asset tags and the contribution expected from each asset;
- visual treatment, camera behavior, dialogue, music, and sound that affect the result;
- identity, prop, geometry, screen-direction, or wardrobe details that must remain stable.

Ask one concise question only when a missing choice would materially change the output. Otherwise state a restrained assumption and proceed.

## Map References Precisely

Use the exact labels shown in the user's interface or request, including spaces and capitalization such as `@Image 1`, `@Video 1`, and `@Audio 1`. Never silently rename assets.

For every referenced asset, state its job in the prompt: character identity, environment, composition, motion, camera path, visual effect, voice, music, or sound. Do not imply that attaching an asset guarantees a perfect copy. If the actual interface label is unknown, use a clearly marked placeholder and tell the user to replace it with the visible tag.

Include only assets that contribute to the current generation. Extra references create competing instructions and make failures harder to diagnose.

## Write The Prompt

1. Open with the generation goal and the first visible state.
2. Describe observable subject actions and environmental reactions instead of relying on mood labels.
3. Preserve ontology and cause: do not make an inanimate object sentient, turn a metaphor into literal magic, or add supernatural behavior unless the user asks for it. Let wind, water, impact, or a character cause visible motion when that is the intended explanation.
4. Order events as a continuous action or a small set of temporal beats. Add exact timestamps only when synchronization matters.
5. Separate subject motion from camera motion so one does not obscure the other.
6. Repeat only the few continuity anchors most likely to drift across cuts.
7. Describe dialogue, ambience, effects, or music when audio is part of the requested result.
8. Add a short constraint line only for probable failure modes. Negative constraints are acceptable when they are clearer than an awkward positive rewrite.

Use natural language rather than a mandatory block template. Include only details that change what should appear or happen. Avoid invented precision such as arbitrary FOV degrees, speed values, fog percentages, Kelvin values, resolution, bitrate, or frame rate unless the user or delivery interface actually requires them.

## Handle Each Generation Mode

- **Text-to-video**: make the opening frame, action progression, camera behavior, ending, and sound legible without depending on unseen context.
- **Image-to-video**: say what must remain anchored from the image and what is allowed to move or change.
- **Multimodal reference**: map each tag to one contribution and resolve conflicts in favor of the user's stated priority.
- **Edit**: identify the target clip, requested change, protected elements, and the intended state after the edit.
- **Extension**: begin from the source clip's final state, preserve motion and audio continuity, then describe only the new continuation.

## Output Contract

Match the response to the request:

- For a straightforward writing request, return one paste-ready prompt in a fenced code block. Add an asset map or one assumption only when needed.
- If the user asks for “只要提示词” or equivalent, return only the prompt code block.
- For revision or diagnosis, give concise findings first and then the revised prompt.
- For teaching, explain the principle and include an example when useful.
- Write in the user's language unless they explicitly request another language. Preserve dialogue in its intended spoken language.

Do not add unsupported claims such as “100% consistent,” “guaranteed identity,” or “this exact setting is required by Seedance.”

## Quality Check

Before returning the result, verify:

- the opening frame is not empty or dependent on prior context;
- every asset tag exists in the request or is clearly marked as a placeholder;
- references have distinct jobs rather than vague “copy this” instructions;
- actions, camera movement, cuts, and sound follow a readable order;
- continuity anchors do not conflict with requested changes;
- the prompt fits the intended duration instead of compressing too many beats;
- technical settings come from the user or interface, not from habit;
- uncertainty and model limitations are not disguised as guarantees.

For real-person references, surface the need for authorization or identity verification when relevant. Do not infer rights from possession of an image, voice, or video.
