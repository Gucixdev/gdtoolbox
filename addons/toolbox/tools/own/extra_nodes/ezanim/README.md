# ezanim

`AnimPlayer`: one node for UI animations. Pick a preset, press play. It replaces the old
`EzAnim`, `EzAnimPlayer` and `UIAnim`.

## Use

Add an `AnimPlayer` as a child of the node to animate (it plays on its parent when
`targets` is empty), then:

1. Choose `preset` and `duration`.
2. Tick `play_on_ready`, or call `play()` from code.

```gdscript
$Panel/AnimPlayer.play()
```

The **Play** button in the Inspector previews it in the editor.

### Presets

`FADE_IN`, `FADE_OUT`, `POP_IN`, `POP_OUT`, `SLIDE_IN`, `SLIDE_OUT`, `FADE_SLIDE_IN`,
`FADE_SLIDE_OUT`, `BOUNCE_IN`, `BOUNCE_OUT`, `WIGGLE`, `PULSE`, `PING`, `SHAKE`, `FLASH`,
`WARN`, `GLITCH`. `NONE` does nothing.

`distance` and `direction` set where slide and bounce come from (IN) or go to (OUT).

## Properties

| Property | Meaning |
|---|---|
| `preset`, `duration` | The effect and its length. |
| `targets` | Paths of the nodes to animate. Empty: the parent. |
| `play_on_ready` | Plays in `_ready`. |
| `auto_play` | A label to play on start. Empty: no autoplay. |
| `effect` | A custom `AnimEffect`. It wins over `preset`. |
| `events` | A sequence of `EzAnimEvent`. When not empty it wins over `effect`. |

## Sequences

An `EzAnimEvent` is one step: a `label`, its `targets`, an `effect` and `start_at` (seconds
from the start). `play("")` plays every event, `play("open")` only the events labelled `open`,
so one node can hold an *open* and a *close* animation.

```gdscript
$AnimPlayer.play("open")
$AnimPlayer.stop()
$AnimPlayer.finished.connect(func(label): print("done ", label))
```

Signals: `started(label)` and `finished(label)`.

## Your own effect

Extend `AnimEffect` (`duration`, `delay`, `ease_curve`), override `apply(node) -> Tween`
and assign it to `effect` or to an event. The built-in ones are in `effects/`
(`effect_fade.gd`, `effect_pop.gd`, `effect_glitch.gd` and so on); `effect_glitch` comes
with two shaders.

## Files

`AnimPlayer.gd`, `AnimEffect.gd`, `EzAnimEvent.gd`, `effects/`, `plugin.gd`.
