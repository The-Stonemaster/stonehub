class_name SKEnv
extends RefCounted
## Himmel, Licht und Nebel je Thema.


static func make(parent: Node, theme: String, sun_rot: Vector3) -> Dictionary:
	var env := Environment.new()
	var sky := Sky.new()
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.3
	env.fog_sky_affect = 0.0
	var sun := DirectionalLight3D.new()
	sun.name = "Sonne"
	sun.rotation_degrees = sun_rot
	sun.shadow_enabled = false
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	match theme:
		"wueste":
			var sm := ProceduralSkyMaterial.new()
			sm.sky_top_color = Color(0.30, 0.52, 0.86)
			sm.sky_horizon_color = Color(0.96, 0.80, 0.62)
			sm.ground_horizon_color = Color(0.96, 0.80, 0.62)
			sm.ground_bottom_color = Color(0.7, 0.5, 0.36)
			sm.sun_angle_max = 20.0
			sky.sky_material = sm
			env.ambient_light_color = Color(0.92, 0.80, 0.70)
			env.ambient_light_energy = 0.62
			env.fog_light_color = Color(0.96, 0.82, 0.66)
			env.fog_depth_begin = 160.0
			env.fog_depth_end = 650.0
			sun.light_color = Color(1.0, 0.93, 0.80)
			sun.light_energy = 1.15
		"stadt":
			var sm2 := ProceduralSkyMaterial.new()
			sm2.sky_top_color = Color(0.16, 0.42, 0.92)
			sm2.sky_horizon_color = Color(0.62, 0.80, 0.98)
			sm2.ground_horizon_color = Color(0.62, 0.80, 0.98)
			sm2.ground_bottom_color = Color(0.4, 0.5, 0.6)
			sky.sky_material = sm2
			env.ambient_light_color = Color(0.78, 0.86, 0.96)
			env.ambient_light_energy = 0.66
			env.fog_light_color = Color(0.70, 0.84, 0.98)
			env.fog_depth_begin = 140.0
			env.fog_depth_end = 520.0
			sun.light_color = Color(1.0, 0.97, 0.9)
			sun.light_energy = 1.05
		"all":
			sky.sky_material = SKArt.space_sky(Vector3(0.5, 0.25, -0.8).normalized())
			env.ambient_light_color = Color(0.45, 0.50, 0.85)
			env.ambient_light_energy = 0.55
			env.fog_light_color = Color(0.04, 0.03, 0.10)
			env.fog_depth_begin = 300.0
			env.fog_depth_end = 1100.0
			sun.light_color = Color(1.0, 0.88, 0.75)
			sun.light_energy = 0.9
		_:
			var sm3 := ProceduralSkyMaterial.new()
			sm3.sky_top_color = Color(0.24, 0.50, 0.92)
			sm3.sky_horizon_color = Color(0.70, 0.84, 0.98)
			sm3.ground_horizon_color = Color(0.70, 0.84, 0.98)
			sm3.ground_bottom_color = Color(0.40, 0.55, 0.45)
			sky.sky_material = sm3
			env.ambient_light_color = Color(0.78, 0.86, 0.92)
			env.ambient_light_energy = 0.62
			env.fog_light_color = Color(0.74, 0.86, 0.98)
			env.fog_depth_begin = 150.0
			env.fog_depth_end = 560.0
			sun.light_color = Color(1.0, 0.96, 0.88)
			sun.light_energy = 1.1
	env.sky = sky
	var we := WorldEnvironment.new()
	we.name = "Umgebung"
	we.environment = env
	parent.add_child(we)
	parent.add_child(sun)
	return {"env": env, "sun": sun, "world_env": we}
