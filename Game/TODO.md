# To do: Day 3 (final day)

1. ~~**PRIORITY: make the tilted view feel more real.**~~ Done: 55° camera, closer zoom, screen shake, muzzle flash, per-ability gunshot sounds.
   - Compare test renders: today's 42°, steeper 55° and 62°, and real 3D perspective
     (`tools/tilt_cmp.py <angle> <ortho|persp> <out.png>`).
   - Pick the angle, then re-render the map (`tilt_map.py` then `tilt_cut.py`) and the
     characters (`tilt_chars.py` then `tilt_sheet.py`) and change the angle in `game/view.gd`.
   - Extra depth ideas to try: closer zoom (`VIEW_WIDTH` in tuning.gd), muzzle-flash light,
     small screen shake on shots and hits, camera leaning toward the mouse, vignette and fog.
2. ~~Dashes~~ (done): hold up to 2, spawn with 2. A kill gives one back (never above 2).
   The HUD dash slot shows both charges.
3. ~~VFX~~ (done): blood splatter when a player is hit (spray plus a few drops on the ground
   that fade), and a low-HP effect (red pulsing screen edges and a heartbeat below about 25% HP).
4. Test on two PCs over LAN (same Wi-Fi, allow Godot through the firewall).
5. Fix whatever the test finds.
6. ~~Export the Windows .exe~~ (done): `GunGame\Build\MAKE_EXE.bat` builds `GunGame.exe`.
   To re-export after changes: Project > Export > Windows > Export Project (needs export
   templates once: Editor > Manage Export Templates > Download and Install).
7. ~~Menu and settings~~ (done): Quit on the main menu, match timer at the top of the HUD,
   Esc menu (back to game / settings / quit = forfeit), settings for music, sound effects and blood.
8. ~~Gun~~ (done): fires twice as fast (15 shots/s), half damage (20/16/25), ammo doubled to 50 + 100.
   Cluster and incendiary damage halved too, since they trigger on every shot.
9. ~~Heal packs~~ (done): a killed player drops a heal pack (DAMAGE.md). Below 100 HP it heals
   you to 100, otherwise +25 (max 200), and refills all ammo. Gone after 7 s.
10. Commit and push (Rudra does this).

Known test-script quirks (not game bugs): the host/client autotest sometimes gets stuck
at character select, and the abilities autotest needs a longer client timeout now that
kills are faster.
