## Gameplay constants shared across the codebase
class_name GameConstants

## Gravitational acceleration (m/s²)
const GRAVITY: float = 9.81

## Spin per stroke (x: sidespin, y: topspin (+) / backspin (-), z: unused), each in [-1, 1]
## (moderate topspin: with the rally pace it gives the arcs of Hawk-Eye tracked rally balls)
const FOREHAND_SPIN: Vector3 = Vector3(0.2, 0.65, 0.0)
const BACKHAND_SPIN: Vector3 = Vector3(-0.15, 0.44, 0.0)
const FOREHAND_SLICE_SPIN: Vector3 = Vector3(0.3, -0.8, 0.0)
const BACKHAND_SLICE_SPIN: Vector3 = Vector3(-0.3, -0.85, 0.0)
const DROP_SHOT_SPIN: Vector3 = Vector3(0.1, -0.85, 0.0)
const VOLLEY_SPIN: Vector3 = Vector3(0.0, -0.15, 0.0)
const DROP_VOLLEY_SPIN: Vector3 = Vector3(0.0, -0.8, 0.0)

## Speed (m/s, toward the net) of a flat first serve of a server without and with full power. It
## makes about 1 km/h per point of serve power: a tour player (77) averages the ~187 km/h of the
## ATP, one of the best servers (96) ~205 and a weak one (61) ~170. Slice and kick serves and
## second serves are slower.
const SERVE_SPEED: Vector2 = Vector2(29.5, 56.7)

## Volleys are short punches that mostly redirect the incoming pace (see Player): own pace
## (m/s) of a volley and of a drop volley from the weakest to the best volleyer, before the
## redirected pace is added, and the extra pace (m/s) of a high ball put away.
const VOLLEY_PUNCH_SPEED: Vector2 = Vector2(14.0, 18.0)
const DROP_VOLLEY_SPEED: Vector2 = Vector2(5.0, 8.0)
const VOLLEY_PUT_AWAY_PACE: float = 6.0

## Default number of steps and time step (s) of a ball trajectory prediction
const TRAJECTORY_PREDICTION_STEPS: int = 280
const TRAJECTORY_TIME_STEP: float = 0.016
## Ball speed (m/s) below which a trajectory prediction stops
const TRAJECTORY_STOP_VELOCITY_THRESHOLD: float = 0.01

## Within this distance of the net (m) players take the ball out of the air instead of letting
## it bounce: up to a step behind the service line
const NET_ZONE_DEPTH: float = 7.5
## Distance from the net (m) players take up to volley
const NET_POSITION_DEPTH: float = 3.5
## Players volley from at least this far from the net (m) so the racket stays clear of it
const VOLLEY_MIN_NET_DISTANCE: float = 1.2
## Volley landing depth range (m from the net). A ball at or below the net has to rise over the
## cord, so it can only be played deep (from VOLLEY_DEPTH_LOW_BALL on); a high ball can be put
## away into a short angle (from VOLLEY_DEPTH_MIN on). A neutral aim goes this far (share of the
## half width) toward the open court, away from the opponent.
const VOLLEY_DEPTH_MIN: float = 4.5
const VOLLEY_DEPTH_LOW_BALL: float = 8.5
const VOLLEY_DEPTH_MAX: float = 11.0
const VOLLEY_OPEN_COURT_AIM: float = 0.6

## A ball in the air at least this high (m) is smashed rather than volleyed
const SMASH_MIN_HEIGHT: float = 2.2
## Farthest from the net (m) players smash; a lob landing deeper is let bounce
const SMASH_MAX_NET_DISTANCE: float = 8.5
## A smash hit from this far (m) from the net loses pace and gets harder, fully from the second
const SMASH_DEEP: Vector2 = Vector2(4.0, 8.5)
## Pace (m/s) of a smash from the weakest to the best net player, and the extra pace of one hit in
## position and on time: a pro's smash leaves the racket at ~150-175 km/h.
const SMASH_SPEED: Vector2 = Vector2(30.0, 35.0)
const SMASH_ATTACK: Vector2 = Vector2(9.0, 13.0)
const SMASH_SPIN: Vector3 = Vector3(0.0, 0.2, 0.0)

## Lobs: height (m) of a high defensive lob, giving time to recover, and of a low attacking one,
## just over the reach of a player at the net; the attacking one has topspin
const LOB_APEX: Vector2 = Vector2(7.5, 4.8)
const LOB_SPIN: Vector2 = Vector2(-0.15, 0.6)
## Landing depth range (m from the net) lobs are aimed at
const LOB_DEPTH: Vector2 = Vector2(8.0, 11.2)

## Half width of the singles court (m)
const COURT_WIDTH_HALF: float = 4.115
## Distance of the baseline from the net (m), as on the court (see Court)
const COURT_LENGTH_HALF: float = 11.885
## Distance of the service line from the net (m)
const SERVICE_LINE: float = 6.40
