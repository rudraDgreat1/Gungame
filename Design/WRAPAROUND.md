# Portal edges for the Alley Arena

The edges of the map work like a simple portal. The old 90° rotating wrap is dropped.

## The rule

- Walk out the **bottom**, come back in at the **top**. Walk out the **top**, come back in at the **bottom**.
- Walk out the **right**, come back in at the **left**. Walk out the **left**, come back in at the **right**.
- You keep the same position along the edge, the same direction and the same speed. Nothing rotates.
- **Only players go through.** Bullets treat the edge as a wall.
- **Every pass costs 10 HP**, but it can't kill you: it stops at 1 HP.

## Arena numbers

- The map is a square, 1920 × 1920 px.
- In Blender it is 24 × 24 units, from -12 to 12, so 1 unit = 80 px.

## The code idea (top-left pixel coordinates, 0 to 1920)

```js
// Call every frame for players only, after moving them.
function portal(p, size = 1920) {
  let used = false;
  if (p.x < 0)          { p.x += size; used = true; }
  else if (p.x >= size) { p.x -= size; used = true; }
  if (p.y < 0)          { p.y += size; used = true; }
  else if (p.y >= size) { p.y -= size; used = true; }
  if (used) p.hp = Math.max(1, p.hp - 10);   // can't kill you, see GAME_MODE.md
}
```

Going out exactly at a corner moves you on both axes at once, but it only counts as one pass (10 HP).

## Bullets

Bullets never go through an edge. The edge acts like a wall: a bullet bounces off it once (as many times as it likes with Ricochet, until it has travelled 800 px), then stops.

## Tips

- Leave the middle of each edge clear of obstacles so players don't come through into a wall.
- Optional later: draw a strip of the opposite side just past each edge so players can see what they're walking into.
