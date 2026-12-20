# spring

Spring-damper animation for Godot 4. The motion is the exact solution of the damped spring equation, so it is stable at any
frame time and can be interrupted at any moment: the velocity carries over, nothing jumps.

- `Spring`: a value (float, Vector2/3/4, Color) that chases `target`. `frequency` is oscillations per second, `ratio` 1 is critically
  damped, below 1 it overshoots.
- `SpringAnim`: a child of a Control; `pop_in`, `pop_out`, `punch`, `slide_in` on scale and alpha (they work inside containers).

Test: `godot --headless --path . --script addons/toolbox/tools/own/extra_nodes/spring/test_spring.gd`.
