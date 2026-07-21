# AIVEO / AIGC Taxonomy

Use the narrowest stable classification that matches how the content will be retrieved later.

## Domains

| Domain | Use |
|---|---|
| `aiveo` | Video production, cinematic generation, shot design, editing and audiovisual pipelines |
| `aigc` | General generative-content work beyond a video-specific production pipeline |
| `shared` | Governance, reusable infrastructure, cross-domain templates and toolchain rules |

## Kinds

| Kind | Active location |
|---|---|
| `prompt` | `prompts/approved/<domain>/<category>/` |
| `workflow` | `workflows/<domain>/` |
| `skill` | `skills/<name>/` |
| `asset` | `assets/<domain>/` or a registered external pointer |

## Prompt Categories

| Category | Retrieval intent |
|---|---|
| `ideation` | Concept discovery, creative direction, mood exploration |
| `story` | Narrative, script beat, sequence or storyboard planning |
| `shot` | Camera, blocking, motion, timing or generation-ready shot prompts |
| `character` | Identity, performance, wardrobe or character consistency |
| `style` | Look development, lighting, color, texture or visual language |
| `audio` | Dialogue, music, sound design or audio-video timing |
| `post-production` | Editing, compositing, grading, subtitles or delivery |
| `general` | Reusable prompt that genuinely spans several categories |

Do not use `general` merely because classification takes effort. If one artifact has independent reusable parts, split them during promotion while preserving a single approval receipt and source hash.

## Naming

- Use lowercase kebab-case for directories, Skill names and stable IDs.
- Preserve the user's display title in the registry.
- Treat a changed source as a new revision with a new hash; never overwrite the approved source without a branch and audit record.

