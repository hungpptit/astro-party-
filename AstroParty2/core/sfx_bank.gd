extends RefCounted

# Short non-musical transients. Starting Hz, ending Hz, duration, noise mix.
const PATCHES := {
	"shot_fired":[1720,145,0.145,0.09],"enemy_shot":[620,116,0.16,0.16],
	"damage_applied":[195,57,0.16,0.72],"shield":[580,1830,0.19,0.10],
	"ship_destroyed":[135,28,0.62,0.84],"projectile_impact":[810,66,0.09,0.8],
	"dash_started":[90,485,0.31,0.54],"respawned":[195,1140,0.34,0.08],
	"reload":[790,1280,0.06,0.27],"pickup":[460,1620,0.17,0.04],
	"portal":[1280,95,0.35,0.08],"warning":[540,1220,0.42,0.01],
	"phase":[78,420,0.51,0.23],"beam":[2680,270,0.42,0.17],
	"blades":[390,95,0.32,0.57],"mine":[160,64,0.23,0.21],"flip":[1250,320,0.25,0.02],
	"click":[1280,560,0.055,0.08],"countdown":[720,700,0.12,0.02],
	"go":[850,1750,0.22,0.03],"engine":[90,90,0.5,0.28]
}
const RATE := 22050

static func build() -> Dictionary:
	var sounds := {}
	var rng := RandomNumberGenerator.new()
	rng.seed=802
	for name in PATCHES:
		var p: Array = PATCHES[name]
		var length := int(RATE*p[2])
		var pcm := PackedByteArray()
		pcm.resize(length*2)
		var phase := 0.0
		var noise := 0.0
		for i in length:
			var t := float(i)/length
			var hz := lerpf(p[0],p[1],1.0-(1.0-t)*(1.0-t))
			phase += TAU*hz/RATE
			noise = lerpf(noise,rng.randf_range(-1,1),0.12 if name in ["ship_destroyed","engine"] else 0.6)
			var tone := sin(phase+0.28*sin(phase*2.0))
			var envelope := minf(1.0,i/48.0)*pow(1.0-t,1.8)
			if name=="engine":
				envelope=1.0
				tone=sin(phase)*0.5+sin(2*phase)*0.23+sin(phase*0.66666667)*0.25
				noise*=sin(PI*t)
			if name=="warning": envelope=sin(PI*t)*absf(sin(3*PI*t))
			var sample := lerpf(tone,noise*1.8,p[3])
			pcm.encode_s16(i*2,int(clampf(sample*envelope,-1,1)*22000))
		var clip := AudioStreamWAV.new()
		clip.format=AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate=RATE
		clip.data=pcm
		if name=="engine":
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
			clip.loop_end=length
		sounds[name]=clip
	return sounds
