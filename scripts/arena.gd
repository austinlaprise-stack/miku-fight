extends Node3D

# Vocal Clash: native Windows arena-fighter prototype.
# Everything is assembled from Godot primitives, so no external character assets are needed.

const ARENA_SIZE := 38.0
var player: Fighter
var opponent: Fighter
var camera: Camera3D
var ui: Label
var message: Label
var menu: Control
var match_running := false
var game_time := 0.0
var screen_shake := 0.0
var pulse: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var locked := true

class Fighter:
	extends Node3D
	var teto := false
	var hp := 100.0
	var meter := 0.0
	var cooldown := 0.0
	var special_cd := 0.0
	var ultimate_cd := 0.0
	var velocity := Vector3.ZERO
	var jump_speed := 0.0
	var attack_timer := 0.0
	var stun := 0.0
	var dash_time := 0.0
	var guarding := false
	var combo := 0
	var combo_timer := 0.0
	var visual: Node3D
	var animator: AnimationPlayer
	var attack_kind := 0
	func find_anim(n: Node) -> AnimationPlayer:
		if n is AnimationPlayer: return n
		for child in n.get_children():
			var found := find_anim(child)
			if found != null: return found
		return null
	func animate_clip(wanted: String) -> void:
		if animator == null: return
		for clip in animator.get_animation_list():
			if String(clip).to_lower().contains(wanted):
				if animator.current_animation != clip: animator.play(clip,.15)
				return
	var limbs: Array[Node3D] = []
	var body_material: StandardMaterial3D
	var hair_material: StandardMaterial3D

	func create_mesh(mesh: Mesh, material: Material, parent: Node3D, pos: Vector3, scale3: Vector3) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = material
		m.position = pos
		m.scale = scale3
		parent.add_child(m)
		return m

	func mat(color: Color, emissive := false) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = 0.08
		m.roughness = 0.36
		if emissive:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = 2.0
		return m

	func sculpt(parent: Node3D, material: Material, rings: Array, sides: int = 32) -> MeshInstance3D:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(rings.size()-1):
			for i in range(sides):
				for corner in [Vector2i(j,i),Vector2i(j+1,i),Vector2i(j+1,i+1),Vector2i(j,i),Vector2i(j+1,i+1),Vector2i(j,i+1)]:
					var r: Vector4 = rings[corner.x]
					var a := TAU*float(corner.y)/float(sides)
					st.set_uv(Vector2(float(corner.y)/sides,float(corner.x)/(rings.size()-1)))
					st.add_vertex(Vector3(cos(a)*r.y,r.x,sin(a)*r.z+r.w))
		st.generate_normals()
		return create_mesh(st.commit(),material,parent,Vector3.ZERO,Vector3.ONE)

	func build(is_teto: bool) -> void:
		teto = is_teto
		visual = Node3D.new()
		add_child(visual)
		body_material = mat(Color("d74468") if teto else Color("33394a"))
		hair_material = mat(Color("ff5477") if teto else Color("28e7d9"))
		var skin := mat(Color("ffd6c4"))
		var accent := mat(Color("ffcc53") if teto else Color("32ecf4"), true)
		var dark := mat(Color("171e33"))
		var white := mat(Color("e9f0f7"))
		sculpt(visual,body_material,[Vector4(1.12,.29,.19,0),Vector4(1.35,.26,.17,0),Vector4(1.55,.23,.16,0),Vector4(1.78,.34,.23,-.03),Vector4(1.98,.39,.19,0),Vector4(2.12,.16,.13,0)])
		create_mesh(CapsuleMesh.new(),skin,visual,Vector3(0,2.23,0),Vector3(.13,.23,.13))
		sculpt(visual,skin,[Vector4(2.32,.03,.06,-.06),Vector4(2.39,.19,.19,-.04),Vector4(2.50,.30,.29,0),Vector4(2.66,.35,.32,0),Vector4(2.83,.33,.31,0),Vector4(2.97,.20,.20,0),Vector4(3.02,.01,.01,0)],48)
		create_mesh(CylinderMesh.new(), dark, visual, Vector3(0,1.25,0), Vector3(.43,.13,.43))
		var tie := create_mesh(BoxMesh.new(),accent,visual,Vector3(0,1.76,-.245),Vector3(.12,.48,.035))
		tie.rotation.z=.06
		for side in [-1.0,1.0]:
			var collar := create_mesh(BoxMesh.new(),white,visual,Vector3(side*.12,2.04,-.16),Vector3(.22,.09,.08))
			collar.rotation.z=side*.4
		var skirt := CylinderMesh.new()
		skirt.top_radius = .31
		skirt.bottom_radius = .68
		skirt.height = .45
		create_mesh(skirt, dark, visual, Vector3(0,1.08,0), Vector3.ONE)
		for k in range(24):
			var a := TAU*k/24.0
			var pleat := create_mesh(BoxMesh.new(),body_material,visual,Vector3(cos(a)*.49,1.07,sin(a)*.49),Vector3(.10,.43,.045))
			pleat.rotation.y=PI/2-a
			pleat.rotation.x=.22
		for side in [-1.0,1.0]:
			var arm := Node3D.new()
			arm.position = Vector3(.43*side,2.08,0)
			visual.add_child(arm)
			create_mesh(CapsuleMesh.new(), body_material, arm, Vector3(.09*side,-.43,0), Vector3(.18,.54,.19))
			create_mesh(SphereMesh.new(), skin, arm, Vector3(.16*side,-.91,0), Vector3(.16,.16,.16))
			limbs.append(arm)
			var leg := Node3D.new()
			leg.position = Vector3(.24*side,.95,0)
			visual.add_child(leg)
			create_mesh(CapsuleMesh.new(), dark, leg, Vector3(0,-.43,0), Vector3(.20,.53,.20))
			create_mesh(BoxMesh.new(), accent, leg, Vector3(0,-.85,-.16),Vector3(.26,.17,.44))
			limbs.append(leg)
			var pony := Node3D.new()
			pony.position = Vector3(.37*side,2.77,.06)
			visual.add_child(pony)
			if teto:
				for j in range(70):
					var a := float(j)*.27
					var radius := .23*(1.0-float(j)/95.0)
					create_mesh(SphereMesh.new(),hair_material,pony,Vector3(.16*side+cos(a)*radius,-float(j)*.015,sin(a)*radius),Vector3(.13,.12,.13))
			else:
				for j in range(7):
					var strand := create_mesh(CapsuleMesh.new(),hair_material,pony,Vector3(.14*side+float(j-3)*.055,-.91-float(j%3)*.10,.10+float(j%2)*.08),Vector3(.12,1.02,.13))
					strand.rotation.z=side*(.10+float(j)*.035)
			limbs.append(pony)
		create_mesh(SphereMesh.new(), hair_material, visual, Vector3(0,2.87,.02), Vector3(.41,.24,.4))
		for x in [-.15,.15]:
			create_mesh(SphereMesh.new(),white,visual,Vector3(x,2.65,-.305),Vector3(.115,.095,.045))
			create_mesh(SphereMesh.new(),hair_material,visual,Vector3(x,2.65,-.348),Vector3(.065,.083,.025))
			create_mesh(SphereMesh.new(),dark,visual,Vector3(x,2.65,-.372),Vector3(.033,.054,.012))
			create_mesh(SphereMesh.new(),white,visual,Vector3(x-.018,2.68,-.384),Vector3(.019,.022,.009))
			var brow := create_mesh(BoxMesh.new(),hair_material,visual,Vector3(x,2.77,-.30),Vector3(.14,.025,.035))
			brow.rotation.z=x*.7
		create_mesh(SphereMesh.new(),skin,visual,Vector3(0,2.56,-.30),Vector3(.045,.055,.06))
		create_mesh(SphereMesh.new(),mat(Color("b96373")),visual,Vector3(0,2.46,-.245),Vector3(.07,.018,.025))
		for j in range(9):
			var bang := create_mesh(CapsuleMesh.new(),hair_material,visual,Vector3(float(j-4)*.068,2.84-float(j%3)*.035,-.27),Vector3(.095,.23,.09))
			bang.rotation.z=-.24+float(j)*.06
		for side in [-1.0,1.0]:
			create_mesh(BoxMesh.new(),dark,visual,Vector3(side*.35,2.67,.02),Vector3(.10,.23,.20))
			create_mesh(BoxMesh.new(),accent,visual,Vector3(side*.405,2.67,.02),Vector3(.025,.15,.13))
		if not teto:
			var folder := OS.get_executable_path().get_base_dir()
			var candidates: Array[String] = ["miku_animated.glb","miku_rigged.glb","miku.glb","hatsune miku 3d model.glb"]
			for filename in DirAccess.get_files_at(folder):
				if filename.to_lower().ends_with(".glb") and not candidates.has(filename):
					candidates.append(filename)
			var loaded := false
			var report := "Miku model not found in "+folder
			for filename in candidates:
				var external := folder.path_join(filename)
				if not FileAccess.file_exists(external): continue
				var doc := GLTFDocument.new()
				var state := GLTFState.new()
				var err := doc.append_from_file(external,state)
				if err != OK:
					report = filename+" import error "+str(err)
					continue
				var model := doc.generate_scene(state) as Node3D
				if model == null:
					report = filename+" could not generate scene"
					continue
				for child in visual.get_children():
					child.visible=false
				visual.add_child(model)
				var bounds := AABB()
				var found_mesh := false
				for node in model.find_children("*","MeshInstance3D",true,false):
					var mesh_node := node as MeshInstance3D
					var box := mesh_node.global_transform * mesh_node.get_aabb()
					bounds = bounds.merge(box) if found_mesh else box
					found_mesh = true
				if found_mesh and bounds.size.y > .001:
					var factor := 3.0 / bounds.size.y
					model.scale=Vector3.ONE*factor
					model.position=-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
				model.rotation.y=PI
				animator=find_anim(model)
				loaded=true
				report="Loaded "+filename+" | animations: "+str(animator != null)
				break
			var log := FileAccess.open(folder.path_join("miku-load.txt"),FileAccess.WRITE)
			if log != null: log.store_string(report)
			if not loaded:
				for child in visual.get_children(): child.visible=false
				var warning := Label3D.new()
				warning.text="MIKU MODEL FAILED TO LOAD\nSee miku-load.txt"
				warning.position=Vector3(0,2,0)
				warning.billboard=BaseMaterial3D.BILLBOARD_ENABLED
				warning.font_size=48
				visual.add_child(warning)
		var ring := TorusMesh.new()
		ring.inner_radius = .65
		ring.outer_radius = .73
		create_mesh(ring, accent, self, Vector3(0,.045,0), Vector3.ONE)

func _ready() -> void:
	_make_environment()
	_make_camera()
	_make_ui()
	_show_menu()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _box(pos: Vector3, size: Vector3, color: Color, glowing := false) -> void:
	var mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mesh.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = .55
	if glowing:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 2.5
	mesh.material_override = m
	mesh.position = pos
	add_child(mesh)

func _make_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10122b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6b8ff")
	env.ambient_light_energy = .65
	env.glow_enabled = true
	env.glow_bloom = .12
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,-35,0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	_box(Vector3(0,-.35,0),Vector3(ARENA_SIZE*2,.7,ARENA_SIZE*2),Color("272b53"))
	for i in range(-20,21,4):
		_box(Vector3(i,.012,0),Vector3(.08,.025,ARENA_SIZE*2),Color("465279"),true)
		_box(Vector3(0,.015,i),Vector3(ARENA_SIZE*2,.025,.08),Color("465279"),true)
	for i in range(24):
		var angle := TAU*i/24.0
		var x := cos(angle)*47.0
		var z := sin(angle)*47.0
		var h := 9.0+float((i*17)%16)
		_box(Vector3(x,h*.5,z),Vector3(3.8,h,4.7),Color("171f3c"))
		for floor_n in range(1,int(h),3):
			_box(Vector3(x,h*.0+float(floor_n),z-2.37),Vector3(2,.18,.05),Color("3ed8ec") if i%2==0 else Color("e95491"),true)
	for i in range(16):
		var a := TAU*float(i)/16.0
		var p := Vector3(cos(a)*32.0,0,sin(a)*32.0)
		_box(p+Vector3(0,.5,0),Vector3(4,1,4),Color("414d65"))
		_box(p+Vector3(0,3,0),Vector3(.24,5,.24),Color("263344"))
		_box(p+Vector3(0,5.5,0),Vector3(2,.18,.6),Color("8deaff"),true)
	for i in range(4):
		var beam := OmniLight3D.new()
		beam.position=Vector3((-1 if i%2==0 else 1)*11,8,(-1 if i/2<1 else 1)*11)
		beam.light_color=Color("46f0f4") if i%2==0 else Color("ff4a7c")
		beam.light_energy=1.7
		beam.omni_range=24
		add_child(beam)

func _make_camera() -> void:
	camera = Camera3D.new()
	camera.current=true
	camera.fov=63
	add_child(camera)

func _make_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	ui=Label.new()
	ui.position=Vector2(24,20)
	ui.add_theme_font_size_override("font_size",22)
	canvas.add_child(ui)
	message=Label.new()
	message.position=Vector2(420,90)
	message.add_theme_font_size_override("font_size",32)
	message.add_theme_color_override("font_color",Color("ffe36b"))
	canvas.add_child(message)
	menu=Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(menu)
	var shade:=ColorRect.new()
	shade.color=Color(0.025,.025,.08,.87)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var panel:=VBoxContainer.new()
	panel.position=Vector2(200,155)
	panel.custom_minimum_size=Vector2(620,350)
	menu.add_child(panel)
	var title:=Label.new()
	title.text="VOCAL CLASH"
	title.add_theme_font_size_override("font_size",58)
	title.add_theme_color_override("font_color",Color("46f5ed"))
	panel.add_child(title)
	var subtitle:=Label.new()
	subtitle.text="3D ARENA BATTLE  |  NATIVE PC PROTOTYPE"
	subtitle.add_theme_font_size_override("font_size",18)
	panel.add_child(subtitle)
	var b1:=Button.new()
	b1.text="PLAY AS MIKU  (VS TETO AI)"
	b1.custom_minimum_size=Vector2(530,62)
	b1.pressed.connect(func(): _start_match(false))
	panel.add_child(b1)
	var b2:=Button.new()
	b2.text="PLAY AS TETO  (VS MIKU AI)"
	b2.custom_minimum_size=Vector2(530,62)
	b2.pressed.connect(func(): _start_match(true))
	panel.add_child(b2)
	var help:=Label.new()
	help.text="WASD move | J light | K heavy | L special | U ultimate\nShift dash | Space jump | I block | Tab lock | R restart"
	panel.add_child(help)

func _show_menu() -> void:
	menu.visible=true
	ui.visible=false
	message.visible=false
	match_running=false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _start_match(as_teto: bool) -> void:
	if is_instance_valid(player): player.queue_free()
	if is_instance_valid(opponent): opponent.queue_free()
	player=Fighter.new()
	player.build(as_teto)
	player.position=Vector3(-6,0,0)
	add_child(player)
	opponent=Fighter.new()
	opponent.build(not as_teto)
	opponent.position=Vector3(6,0,0)
	add_child(opponent)
	player.rotation.y=-PI/2.0
	opponent.rotation.y=PI/2.0
	menu.visible=false
	ui.visible=true
	message.visible=true
	message.text=""
	match_running=true
	game_time=0
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_show_menu()
		return
	if not match_running:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_R and is_instance_valid(player): _start_match(player.teto)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB: locked=not locked
			KEY_J: _attack(player,opponent,0)
			KEY_K: _attack(player,opponent,1)
			KEY_L: _attack(player,opponent,2)
			KEY_U: _attack(player,opponent,3)
			KEY_R: _start_match(player.teto)
			KEY_SHIFT: _dash(player)

func _dash(f: Fighter) -> void:
	if f.dash_time>0 or f.stun>0:return
	f.dash_time=.18
	f.velocity=(f.global_transform.basis.z*-1.0).normalized()*23.0
	_burst(f.position+Vector3(0,1.2,0), Color("ff5279") if f.teto else Color("4ffcef"), 9)

func _attack(f: Fighter, victim: Fighter, typ: int) -> void:
	if f.stun>0 or f.cooldown>0 or not match_running:return
	if typ==2 and f.special_cd>0:return
	if typ==3 and (f.meter<65 or f.ultimate_cd>0):return
	var dmg: float = ([8.0,16.0,25.0,42.0] if f.teto else [5.0,10.0,17.0,36.0])[typ]
	var reach: float = ([3.4,4.5,8.0,10.0] if f.teto else [4.0,6.0,18.0,23.0])[typ]
	f.cooldown=[.45,.72,1.15,1.8][typ]
	f.attack_kind=typ
	f.attack_timer=[.45,.72,1.15,1.8][typ]
	
	if typ==2:
		f.special_cd=3.5
		message.text="CRIMSON DRILL" if f.teto else "SONIC PULSE"
		if f.teto:
			var rush := (victim.position-f.position)
			rush.y=0
			f.position += rush.normalized()*minf(5.0,maxf(0.0,rush.length()-2.0))
	if typ==3:
		f.ultimate_cd=6
		f.meter-=65
		message.text="CRIMSON OVERDRIVE!" if f.teto else "INFINITE SYMPHONY!"
	var color:=Color("ff5379") if f.teto else Color("29f5ef")
	var forward := (victim.position-f.position).normalized()
	if typ<2:
		_attack_ring(f.position+Vector3(0,1.4,0)+forward*1.5,color,1.8 if typ==0 else 3.2,.28,Vector3(PI/2,0,0))
		f.position+=forward*minf(1.2,maxf(0.0,f.position.distance_to(victim.position)-2.2))
	if typ==2:
		for i in range(5):
			_attack_ring(f.position+forward*float(i)*2.5+Vector3(0,1.5,0),color,2.5,.55+float(i)*.08,Vector3(PI/2,0,0))
		_burst(f.position+Vector3(0,1.2,0),color,32)
		for n in range(9):
			var point := f.position.lerp(victim.position,float(n)/9.0)+Vector3(0,1.5,0)
			_burst(point,color,5)
	if typ==3:
		_burst(victim.position+Vector3(0,1.2,0),color,50)
		screen_shake=.6
		for i in range(7):
			_attack_ring(victim.position+Vector3(0,.2+float(i)*.55,0),color,4.0+float(i)*.7,.8+float(i)*.12,Vector3.ZERO)
	var dist:=f.position.distance_to(victim.position)
	var facing: Vector3=(victim.position-f.position).normalized()
	var angle:=(-f.global_transform.basis.z).dot(facing)
	if dist<reach and (typ>=2 or angle>-.1):
		var reduction:=.22 if victim.guarding else 1.0
		var applied:=dmg*reduction
		victim.hp=maxf(0,victim.hp-applied)
		victim.stun=.12 if victim.guarding else [.15,.4,.5,1.1][typ]
		victim.velocity=facing*([3.0,7.0,12.0,19.0][typ])
		f.meter=minf(100.0,f.meter+applied*.9+2)
		f.combo+=1
		f.combo_timer=2.0
		_burst(victim.position+Vector3(0,1.5,0),color,10+typ*7)
		screen_shake=maxf(screen_shake,.1+typ*.12)
		if victim.hp<=0:
			match_running=false
			message.text=("MIKU" if f.teto==false else "TETO")+" WINS!  PRESS R TO RESTART"
	else:
		_burst(f.position+Vector3(0,1.6,0)+facing*2,color,5)

func _attack_ring(origin: Vector3, color: Color, radius: float, duration: float, tilt: Vector3) -> void:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius=.86
	mesh.outer_radius=1.0
	node.mesh=mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(color.r,color.g,color.b,.85)
	mat.emission_enabled=true
	mat.emission=color
	mat.emission_energy_multiplier=4.0
	node.material_override=mat
	add_child(node)
	node.position=origin
	node.rotation=tilt
	node.scale=Vector3.ONE*.15
	var tw := create_tween().set_parallel(true)
	tw.tween_property(node,"scale",Vector3.ONE*radius,duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat,"albedo_color",Color(color.r,color.g,color.b,0),duration)
	tw.chain().tween_callback(node.queue_free)

func _burst(origin: Vector3, color: Color, count: int) -> void:
	for j in range(count):
		var m:=MeshInstance3D.new()
		var s:=SphereMesh.new()
		s.radius=.06+randf()*.10
		s.height=s.radius*2
		m.mesh=s
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=color
		mat.emission_enabled=true
		mat.emission=color
		mat.emission_energy_multiplier=3
		m.material_override=mat
		m.position=origin
		add_child(m)
		effects.append({"node":m,"vel":Vector3(randf_range(-8,8),randf_range(-2,9),randf_range(-8,8)),"life":randf_range(.25,.8)})

func _fighter_update(f: Fighter,dt:float,is_player:bool)->void:
	f.cooldown=maxf(0,f.cooldown-dt)
	f.special_cd=maxf(0,f.special_cd-dt)
	f.ultimate_cd=maxf(0,f.ultimate_cd-dt)
	f.attack_timer=maxf(0,f.attack_timer-dt)
	f.stun=maxf(0,f.stun-dt)
	f.combo_timer-=dt
	if f.combo_timer<0:f.combo=0
	var target:=opponent if is_player else player
	var delta:=target.position-f.position
	var dir:=delta.normalized()
	var moving:=false
	f.guarding=false
	if is_player and match_running:
		var input:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
		if input.length()>1:input=input.normalized()
		var fwd:=Vector3(-camera.global_transform.basis.z.x,0,-camera.global_transform.basis.z.z).normalized()
		var right:=Vector3(camera.global_transform.basis.x.x,0,camera.global_transform.basis.x.z).normalized()
		var movement:=fwd*-input.y+right*input.x
		if f.stun<=0 and f.dash_time<=0:
			f.velocity.x=movement.x*9
			f.velocity.z=movement.z*9
		moving=movement.length()>.05
		f.guarding=Input.is_key_pressed(KEY_I) and f.stun<=0
		if Input.is_key_pressed(KEY_SPACE) and f.position.y<.05 and f.stun<=0:
			f.jump_speed=10.5
	elif match_running and f.stun<=0:
		if delta.length()>4 and f.dash_time<=0:
			f.velocity.x=dir.x*5.2
			f.velocity.z=dir.z*5.2
			moving=true
		elif f.dash_time<=0:
			f.velocity.x=0
			f.velocity.z=0
		if f.cooldown<=0:
			var roll:=randf()
			if delta.length()<4.3 and roll<.075: _attack(f,target,1 if randf()<.4 else 0)
			elif delta.length()<9 and roll<.014:_attack(f,target,2)
			elif f.meter>=65 and roll<.013:_attack(f,target,3)
	if f.stun>0:
		f.velocity.x=move_toward(f.velocity.x,0,dt*16)
		f.velocity.z=move_toward(f.velocity.z,0,dt*16)
	if f.dash_time>0:
		f.dash_time=maxf(0,f.dash_time-dt)
	elif f.stun>0:
		pass
	f.jump_speed-=25*dt
	f.position+=Vector3(f.velocity.x,f.jump_speed,f.velocity.z)*dt
	if f.position.y<0:
		f.position.y=0
		f.jump_speed=0
	f.position.x=clampf(f.position.x,-ARENA_SIZE+1,ARENA_SIZE-1)
	f.position.z=clampf(f.position.z,-ARENA_SIZE+1,ARENA_SIZE-1)
	if locked or not is_player:
		var angle:=atan2(-dir.x,-dir.z)
		f.rotation.y=lerp_angle(f.rotation.y,angle,minf(1,dt*12))
	if f.animator != null:
		if f.hp<=0: f.animate_clip("hit")
		elif f.stun>0: f.animate_clip("hit")
		elif f.attack_timer>0: f.animate_clip(["punch","kick","special","ultimate"][f.attack_kind])
		elif f.guarding: f.animate_clip("guard")
		elif f.dash_time>0: f.animate_clip("dodge")
		elif f.position.y>.1: f.animate_clip("jump")
		elif moving: f.animate_clip("run")
		else: f.animate_clip("idle")
	var phase:=game_time*13
	var walk_scale:=1.0 if moving and f.position.y<.1 else .15
	if f.limbs.size()>=6:
		f.limbs[0].rotation.x=sin(phase)*.52*walk_scale-f.attack_timer*2.8
		f.limbs[0].rotation.z=sin(f.attack_timer*8.0)*.9
		f.limbs[3].rotation.z=-sin(f.attack_timer*6.0)*.7
		f.limbs[3].rotation.x=-sin(phase)*.52*walk_scale-f.attack_timer*.8
		f.limbs[1].rotation.x=-sin(phase)*.7*walk_scale
		f.limbs[4].rotation.x=sin(phase)*.7*walk_scale
		f.limbs[2].rotation.z=sin(phase*.5)*.08
		f.limbs[5].rotation.z=-sin(phase*.5)*.08
	f.visual.rotation.z=sin(phase*.5)*.02 if moving else 0.0
	f.visual.position.y=sin(phase)*.05*walk_scale
	f.visual.scale=Vector3.ONE*(1.0+.05*sin(f.attack_timer*12)) if f.attack_timer>0 else Vector3.ONE

func _process(dt:float)->void:
	game_time+=dt
	if is_instance_valid(player) and is_instance_valid(opponent):
		_fighter_update(player,dt,true)
		_fighter_update(opponent,dt,false)
		var focus:=player.position+Vector3(0,2.1,0)
		var away: Vector3
		if locked:
			away=(player.position-opponent.position).normalized()
			away=(away+Vector3(-.55,0,.8)).normalized()
		else:
			away=Vector3(0,0,1)
		var cinematic := player.attack_timer>0 and player.attack_kind==3
		var destination:=focus+away*(4.5 if cinematic else 6.5)+Vector3(0,1.4 if cinematic else 2.5,0)
		camera.fov=lerpf(camera.fov,48.0 if cinematic else 70.0,minf(1.0,dt*5))
		camera.position=camera.position.lerp(destination,minf(1,dt*5))
		if screen_shake>0:camera.position+=Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*screen_shake*.4
		camera.look_at(focus.lerp(opponent.position+Vector3(0,1.5,0),.16))
		ui.text="MIKU / TETO ARENA  |  %s: %d HP  [ULT %d%%]   VS   %s: %d HP\nJ LIGHT  K HEAVY  L SPECIAL  U ULTIMATE  SHIFT DASH  SPACE JUMP  I GUARD  TAB LOCK  ESC MENU" % ["TETO" if player.teto else "MIKU",int(player.hp),int(player.meter),"MIKU" if player.teto else "TETO",int(opponent.hp)]
		if match_running and message.text!="" and player.attack_timer<=0 and opponent.attack_timer<=0:message.text=""
	screen_shake=maxf(0,screen_shake-dt*2)
	for i in range(effects.size()-1,-1,-1):
		var e=effects[i]
		e.life-=dt
		e.node.position+=e.vel*dt
		e.vel.y-=14*dt
		e.node.scale=Vector3.ONE*maxf(.02,e.life*1.8)
		if e.life<=0:
			e.node.queue_free()
			effects.remove_at(i)
