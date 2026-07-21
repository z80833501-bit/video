# Seedance Prompt Patterns

Use these patterns as modular guidance, not mandatory templates. A short clear prompt is preferable to a long prompt whose instructions compete.

## Core Pattern

Include only the fields that affect the requested generation:

```text
Goal and opening state
References and the job of each tag
Action or timed beats
Camera behavior
Continuity anchors
Audio
Style and format constraints supplied by the user
Short failure-focused constraints
```

The order can change when another order reads more naturally. Preserve cause and effect: a subject acts, the environment responds, the camera follows for a reason, and the final state is observable.

## Reference Mapping

Prefer explicit contribution mapping:

```text
Use @Image 1 for the protagonist's face, hair, and green coat.
Use @Image 2 for the station architecture and wet platform geometry.
Follow the lateral camera motion and pacing from @Video 1 without copying its subject.
Use the speaking voice from @Audio 1 for the single line of dialogue.
```

If two references conflict, state which one wins for the conflicting property. Avoid broad instructions such as “copy every detail from all references.”

## Text-To-Video

Make the first frame and progression self-contained:

```text
雨夜的旧城区路口，一名外卖员停在积水边，先看向熄灭的路灯，再抬头寻找门牌。镜头从街对面的中景缓慢横移，与他保持平行；车灯掠过时，水面反光短暂照亮他的脸。他跨过积水走向画面右侧的旧楼入口，镜头停在仍轻微晃动的门牌上。只有雨声、远处车辆声和鞋底踏水声，不加旁白。
```

This is enough when the user did not request a lens table, precise timing, or delivery settings.

## Image-To-Video

Separate stable identity from allowed motion:

```text
Use @Image 1 as the opening composition and character reference. Keep her facial identity, short black hair, red wool coat, and the cafe layout stable. She looks up from the letter, inhales, then folds it once with both hands. Steam continues to rise from the cup and pedestrians pass softly outside the window. The camera makes a restrained push toward her hands; the scene ends as she places the folded letter beneath the cup.
```

Do not ask the image to remain completely unchanged while also requesting large camera parallax or a major viewpoint shift.

## Multimodal Multi-Shot

Use timing only when the beats must fit a fixed duration:

```text
Create a 15-second three-shot short film. Use @Image 1 for the courier's identity and yellow rain jacket, @Image 2 for the alley geometry, and @Audio 1 for the low electronic pulse.

0-5s: wide view down the wet alley; the courier runs toward camera as shop shutters close behind him. The pulse begins under rain and footsteps.
5-10s: cut to a side tracking view; he slides beneath a half-closed shutter, the parcel held against his chest, maintaining the same jacket, parcel, rain direction, and screen direction.
10-15s: close view inside the dark shop; he catches his breath and places the dry parcel on the counter. The pulse resolves, leaving rain outside and one clear exhale.
```

Reduce the number of beats when each action cannot read clearly within the requested duration.

## Edit

Name the change and the protected state:

```text
Edit @Video 1. Replace the blank wall behind the speaker with the bookstore interior from @Image 1. Preserve the speaker's face, lip movement, body motion, framing, camera movement, foreground table, and original dialogue. Match the new background's perspective and light direction to the source clip; the final result remains one continuous shot.
```

Do not describe unrelated parts of the clip unless they must remain protected.

## Extension

Continue from the actual end state:

```text
Extend @Video 1 from its final frame. The cyclist continues moving toward frame right at the same pace while the camera maintains the existing rear three-quarter follow. A tram enters the background intersection, its bell sounding once; the cyclist slows, looks left, and stops before the crossing. Preserve the rider, bicycle, weather, light direction, motion continuity, and existing street ambience.
```

Avoid restarting the source action or summarizing earlier events.

## Diagnosis Heuristics

| Symptom | Likely prompt issue | Revision move |
|---|---|---|
| identity drifts | too many appearance sources or long conflicting prose | choose one identity source and keep a few visible anchors |
| motion looks confused | subject and camera movement are mixed together | describe them in separate sentences and restore cause/effect |
| cuts feel rushed | too many beats for the duration | remove beats or lengthen the requested duration |
| reference is ignored | its contribution is vague | assign the tag one explicit job |
| edit changes protected content | only the replacement was described | name the elements that must remain stable |
| extension restarts the scene | prompt does not begin at the final source state | state the last pose, direction, speed, camera, and audio state |
| sound feels detached | audio has no timing relationship to action | attach dialogue and effects to visible beats |

## Constraint Style

Use a short constraint only when there is a specific failure risk:

```text
Keep the parcel dry and in his hands across all three shots. No generated captions or logos.
```

Both positive anchors and concise negative constraints are valid. Clarity matters more than forcing every sentence into one grammatical style.
