extends Node3D
## Tool motion and the corresponding wrist targets share the same transform.
const Station := preload("res://scenes/depot/station.gd")
var props := {}
var task := -1
var phase := 0.
var grips := []

func update(job: Dictionary,dt: float):
	if job.is_empty() or job.progress<=0.:
		if task!=-1:
			hide()
			task=-1
			grips.clear()
		return
	if job.task!=task:
		task=job.task
		for prop in props.values(): prop.hide()
		if not props.has(task):
			props[task]=Station.put(self,Station.TOOLS[task],Vector3.ZERO)
		props[task].show()
		show()
		phase=job.progress
	phase=move_toward(phase+dt,job.progress,dt*.35)
	var k:=clampf(phase/2.5,0.,1.)
	if task==0:
		var sweep:=sin(k*TAU*3.)
		position=Vector3(sweep*.43,.02,-.92+.19*sweep*sweep)
		rotation=Vector3(.34,-sweep*.28,sweep*.28)
		grips=[transform*Vector3(0,1.31,0),transform*Vector3(0,.92,0)]
	elif task==1:
		position=Vector3(0,.03,-.83)
		rotation=Vector3.ZERO
		grips=[Vector3(-.25,.84,-.57),Vector3(.25,.84,-.57)]
		props[task].scale=Vector3.ONE*(1.-k*.94)
	else:
		var lift:=smoothstep(.0,.37,k)
		position=Vector3(0,.055+.94*lift,-.9+.32*lift)
		rotation=Vector3(-.18*lift,.09*sin(k*TAU*2.),0)
		var w:=.38 if task==2 else .26
		grips=[transform*Vector3(-w,.23,0),transform*Vector3(w,.23,0)]
