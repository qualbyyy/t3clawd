# Desktop Clawd

- Check Wayland drag and rebound through actual pointer input. A bottom-edge regression needs a fast downward flick followed by one tiny pointer motion near the bottom before release. A single large synthetic move will miss this regression.
- Compute release velocity from recent pointer samples in screen coordinates. The last motion event can be a small remainder as the pointer hits the display edge.
