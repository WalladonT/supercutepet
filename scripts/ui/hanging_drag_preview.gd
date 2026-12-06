extends Control
## Cursor is the suspension point; only the hanging artwork rotates.
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
const MAX_ANGLE := 0.38
var hanger: Node2D
var portrait: Sprite2D
var angle: float = 0.0
var angular_velocity: float = 0.0
var last_pointer := Vector2.ZERO
var filtered_velocity := Vector2.ZERO
var base_scale := Vector2.ONE
static var bounds_cache: Dictionary = {}

func setup(texture: Texture2D, display_width: float) -> void:
 hanger=$Hanger
 portrait=$Hanger/Portrait
 portrait.texture = texture
 var key := texture.resource_path
 if not bounds_cache.has(key):
  var image := texture.get_image()
  var visible := image.get_used_rect()
  # Ignore isolated transparent-edge specks above the head/top of the icon.
  for y in range(visible.position.y,visible.end.y):
   var solid := 0
   for x in range(visible.position.x,visible.end.x,4):
    if image.get_pixel(x,y).a > 0.5: solid += 1
   if solid >= maxi(3,visible.size.x/80):
    visible.size.y -= y-visible.position.y
    visible.position.y = y
    break
  bounds_cache[key] = visible
 var bounds: Rect2 = Rect2(bounds_cache[key])
 if bounds.size.x <= 0: bounds = Rect2(Vector2.ZERO,texture.get_size())
 base_scale = Vector2.ONE * display_width / bounds.size.x
 portrait.scale = base_scale
 # The visible top-center stays under the cursor, regardless of PNG padding.
 portrait.position = -Vector2(bounds.get_center().x,bounds.position.y)*base_scale

func _ready() -> void:
 last_pointer = get_global_mouse_position()
 # A tiny pickup swing makes the object feel suspended immediately.
 angular_velocity = 0.8
 queue_redraw()

func _draw() -> void:
 draw_set_transform(Vector2(8,108),0,Vector2(1,0.22))
 draw_circle(Vector2.ZERO,40,Color(0.35,0.25,0.32,0.12))
 draw_set_transform(Vector2.ZERO)
 draw_line(Vector2.ZERO,Vector2(0,10),Color("9b8299"),1.5,true)
 draw_arc(Vector2(0,10),3,0,TAU,16,Color("d2b5bd"),1.5,true)

func _process(delta: float) -> void:
 if delta <= 0: return
 var pointer := get_global_mouse_position()
 step_motion((pointer-last_pointer)/delta,delta)
 last_pointer = pointer

func step_motion(velocity: Vector2, delta: float) -> void:
 if Feel.reduced_motion:
  hanger.rotation=0
  return
 var dt := minf(delta,0.05)
 filtered_velocity = filtered_velocity.lerp(velocity.limit_length(1800),1.0-exp(-12.0*dt))
 # Moving right leaves the suspended body trailing left; reverse to swing back.
 var target := clampf(filtered_velocity.x*0.00022,-MAX_ANGLE,MAX_ANGLE)
 var remaining := dt
 while remaining > 0:
  var step := minf(remaining,1.0/120.0)
  angular_velocity += ((target-angle)*90.0-angular_velocity*12.0)*step
  angle = clampf(angle+angular_velocity*step,-MAX_ANGLE,MAX_ANGLE)
  remaining -= step
 hanger.rotation = angle
 var stretch := clampf(filtered_velocity.y*0.000025,-0.035,0.035)
 portrait.scale = base_scale*Vector2(1.0-stretch,1.0+stretch)
 # Re-anchor after squash/stretch so the head never slips off the hook.
 var bounds: Rect2 = Rect2(bounds_cache.get(portrait.texture.resource_path,Rect2(Vector2.ZERO,portrait.texture.get_size())))
 portrait.position = -Vector2(bounds.get_center().x,bounds.position.y)*portrait.scale
