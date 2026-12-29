# Release Notes

## Unreleased

- **Four Grand Slams.** The Australian Open, Roland-Garros and Wimbledon join the US Open, each with
  its own stadium, court, boards, score panel and light by day and by night. Play them as a
  tournament, in the season or in a single match.
- **Clay and grass up close.** Both have a real relief, balls, slides and steps leave marks pressed
  into the ground, clay throws up dust, and the lawn has standing blades and wears off.
- **Sweat and dirt.** Players sweat visibly after two or three games, on the skin and the clothes,
  and get dirty on clay and grass.
- **Clay and grass courts.** Each surface has its own bounce, speed, sliding, sounds and tactics of
  the CPU. Pick a stadium in the player selection.
- **Season.** Twelve tournaments in a year, with ranking points to defend, form and a rival.
- **Roger Federer.** With his own face, one-handed backhand, forehand, slice and serve. He and Rafael
  Nadal are listed as retired players at the end of the player selection.
- **Net play.** CPU players follow short balls to the net and volley there, and some serve and
  volley. Your own volleys reach farther and forgive the timing.
- **Drop shots by the CPU.** Alcaraz, Bublik, Moutet, Musetti and others play them often, each as much
  as they like them (see the play style of a player).
- **No more swings at nothing.** Players run through a ball they are late for and stretch for it, and
  do not swing at one they cannot reach. They no longer lob without need.
- **Eyes on the ball.** The ball kids and the whole stand follow the ball with their heads.
- **Full strokes.** Every stroke now has its whole follow-through: the racket swings out, the weight
  goes over onto the front foot and the player recovers. Hit on the run, too, it has its own legs and
  stance. The rackets of the backhands follow the path seen in slow-motion videos.
- **New running and walking.** Walk, jog, run, side step and backpedal come from real motion
  capture. Players lift their knees, and run sideways to wide balls rather than stumble.
- **Side steps.** Players shuffle and cross over on short ways to the ball, facing the net, and only
  turn to run for the far ones.
- **Feet that grip.** Players take real steps whenever they move, also while they prepare a stroke or
  recover from one, and a foot on the ground stays where it is. They shuffle back to the middle in
  clear side steps, and are set for the stroke earlier.
- **Even motion.** Players, ball kids and the ball move evenly at any frame rate; below 60 pictures a
  second they used to stutter.
- **Straight to the next point.** The picture cuts to the players in position, without walks, breaks on
  the bench or replays, and the cameras between points show players and crowd from farther away.
- **Cleaner serves and strokes.** Rackets no longer twist in the hand or swing through the body, and
  returns of serve are full strokes.
- **Round swings.** The racket goes through every stroke in one round movement, without hooks or sudden
  turns of the wrist, and one movement flows into the next: running, stroke and recovery.
- **Medvedev's own forehand.** He finishes it high over the head again, as he really does.
- **Serves that go on.** Servers land in the court and go on from there, instead of gliding back.
- **More running.** Players cross over and run sooner instead of shuffling, with their arms swinging.
- **Second serves from the pocket.** After a fault the server stays at the line and takes the next
  ball out of the pocket.
- **German, Spanish and French.** Pick the language in the interface options. The menus have a
  new font, Figtree, with the letters of all languages.
- **Automated tests** of the rules, the ball, saved games, seasons, translations and whole CPU
  matches; GitHub runs the quick ones for every change.

## Pelota 0.3.0-alpha

The third alpha is all about the players: no more look-alikes, every player in the draw now has
their own build, face and kit.

### Highlights

- **A body for every player.** Alcaraz, Auger-Aliassime, Djokovic, Medvedev, Nadal, Rublev,
  Ruud, Sinner, Tsitsipas and Zverev each have their own body. Everyone else in the draw gets
  one of eight bodies that fits their real height, instead of all sharing the same one.
- **Real tennis kits.** Shirts, shorts and socks in each player's colors, with designs like
  contrast sleeves, yokes, chest bands, sashes, side panels, stripes and fades. Shoes match the
  kit, and some players wear a headband or wristbands. The fabric shows its knit and its folds.
- **Faces that differ.** Six skin tones, from light to dark and young to mature, with fine
  pores. Seven eye colors, and the hair color now carries over to eyebrows and eyelashes.
- **A new tennis ball.** Optic yellow felt with fuzzy fibers, a white rubber seam and a
  printed logo.

## Pelota 0.2.0-alpha

The second alpha: a much richer tournament, new ways to control your player, matches you can
continue later and a big step up in looks.

### Highlights

- **Tournament draw like on a tournament website.** The full bracket with your path through it
  highlighted, a profile for every player, head-to-head cards with each player's chance to win
  and the tale of the tape (ranking, age, height, serve, return, rally), and the headlines of
  the tournament: upsets, comebacks, five-setters, long tiebreaks and bagels.
- **Continue your match.** Matches are saved after every point. Pick up where you left off
  with *Continue Match* in the main menu or on the tournament screen.
- **Play with keyboard and mouse.** Move with W A S D and aim with the mouse, or choose the
  keyboard-only layout with nine aim zones (Options, *Keyboard Layout*). The tutorial shows
  both.
- **Pick your controller.** In the player select menu every connected keyboard and gamepad is
  a row: move it left for player 1, right for player 2, leave it in the middle for the CPU.
  The pause menu's new *Controllers* window lets you swap mid-match, or let the CPU take over.
- **Strokes that feel right.** A new animation system times every swing to meet the ball,
  with smoother footwork and full follow-throughs. The ball now visibly spins, grips the
  court on the bounce and rolls.
- **A more realistic stadium.** Real materials everywhere: brick facade, concrete stands,
  painted steel, plastic seats, fabric and rubber on the benches. The hard court has the fine
  grain of its sand-filled paint and the scuff marks of players' shoes, under a new sky. The
  menu background is lit exactly like a match.

### Also new

- Sharp split screen on high-DPI displays.
- Players' skin, eyes, clothes and shoes look more natural.
- Music pauses and resumes instead of starting the song over.
- The serve clock only runs before a first serve.

### Fixes

- Backhands no longer swing wrong.
- Split screen runs faster: the hidden full-screen view is no longer drawn behind it.
- The player's head only turns towards things in front of them.

## Pelota 0.1.0-alpha

The first public alpha of Pelota, a free and open source 3D tennis game for Windows and Linux.

- Play a quick match against the CPU or a friend on the same computer, with split screen.
- Play through a 128-player tournament draw, or practice against a ball machine.
- Three shot buttons plus aim: time your release for the perfect shot.
- A packed US Open stadium with a chair umpire, TV graphics and broadcast camera cuts.
- Graphics presets from low to ultra, and a crowd you can thin out.

This is an early alpha: expect bugs and missing features. Please report problems at
https://github.com/mbkma/pelota/issues.
