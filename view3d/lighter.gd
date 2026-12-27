extends Node
## Applies the Graphics setting (settings/graphics.gd) to the 2.5D view, and again whenever
## it changes. main.gd adds one next to the view. It finds what to turn down from the outside,
## so the view's builders stay as they are:
##
## - Grass: every MultiMesh drawn with grass.gdshader shows one blade in GRASS_KEPT. The
##   blades are reordered once so that those are spread evenly over each chunk.
## - Shadows: the sun's shadows are off.
## - Glow: the WorldEnvironment's glow is off.
## - Sparkles: looping particles (fireflies, the crystal's sparkles) stop and hide. One-shot
##   bursts still play, since they show something happening.
## - Extras: anything with the meta "lighter_hide" (the glade's light shafts) hides.
##
## Anything added to the view later, like a new area's grass, is turned down too.

const GRASS_SHADERS := ["res://view3d/grass.gdshader", "res://view3d_v2/shaders/grass_v2.gdshader"]
const GRASS_KEPT := 4                   # Lighter keeps one blade in this many

var view: Node3D
var graphics: Node                      # the Graphics autoload, looked up at run time


func _ready() -> void:
	name = "Lighter"
	graphics = get_node("/root/Graphics")
	graphics.changed.connect(apply.unbind(1))
	view.child_entered_tree.connect(_on_added)
	apply.call_deferred()               # once the view has built itself


func apply() -> void:
	if not is_instance_valid(view):
		return
	for node in _all(view):
		_apply_to(node)


func _on_added(node: Node) -> void:
	_apply_to.call_deferred(node)


func _apply_to(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var lighter: bool = graphics.lighter
	if node is DirectionalLight3D:
		if not node.has_meta("full_shadows"):
			node.set_meta("full_shadows", node.shadow_enabled)
		node.shadow_enabled = node.get_meta("full_shadows") and not lighter
	elif node is WorldEnvironment and node.environment:
		if not node.has_meta("full_glow"):
			node.set_meta("full_glow", node.environment.glow_enabled)
		node.environment.glow_enabled = node.get_meta("full_glow") and not lighter
	elif node.has_meta("lighter_hide") and node is Node3D:
		node.visible = not lighter
	elif node is CPUParticles3D or node is GPUParticles3D:
		if node.one_shot:
			return
		node.emitting = not lighter
		node.visible = not lighter
	elif node is MultiMeshInstance3D and is_grass(node):
		var mm: MultiMesh = node.multimesh
		if lighter:
			_spread(mm)
			mm.visible_instance_count = ceili(mm.instance_count / float(GRASS_KEPT))
		else:
			mm.visible_instance_count = -1


static func is_grass(node: MultiMeshInstance3D) -> bool:
	var material := node.material_override as ShaderMaterial
	return node.multimesh != null and material != null and material.shader != null \
			and material.shader.resource_path in GRASS_SHADERS


## Puts blades 0, 4, 8... first, then 1, 5, 9... and so on, so showing the first quarter
## shows a quarter of the blades spread over the whole chunk. Done once per MultiMesh.
static func _spread(mm: MultiMesh) -> void:
	if mm.has_meta("spread"):
		return
	mm.set_meta("spread", true)
	var n := mm.instance_count
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in n:
		transforms.append(mm.get_instance_transform(i))
		colors.append(mm.get_instance_color(i) if mm.use_colors else Color.WHITE)
	var j := 0
	for start in GRASS_KEPT:
		for i in range(start, n, GRASS_KEPT):
			mm.set_instance_transform(j, transforms[i])
			if mm.use_colors:
				mm.set_instance_color(j, colors[i])
			j += 1


static func _all(root: Node) -> Array[Node]:
	var out: Array[Node] = [root]
	for child in root.get_children():
		out.append_array(_all(child))
	return out
