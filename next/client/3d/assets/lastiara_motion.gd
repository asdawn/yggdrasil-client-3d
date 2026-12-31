extends RefCounted
## R99's walk and run were authored with the same left/right swing phase.
## Sample local tracks, never advance a second player on the live skeleton.
const START := .16
const STOP := .20
const CHANGE := .24
var walk:Animation
var run:Animation
var tracks:Array[Vector2i]=[]
var phase:=0.
var amount:=0.
var sprint:=0.
var previous:=""
var last_elapsed:=0.
var source:Array[Transform3D]=[]
var blend_time:=0.
var blend_age:=0.
var carry:=0.

func bind(visual:Node3D, sk:Skeleton3D) -> bool:
	for player in visual.find_children("*","AnimationPlayer",true,false):
		if player.has_animation("walk") and player.has_animation("run"):
			walk=player.get_animation("walk")
			run=player.get_animation("run")
			break
	if not walk or not run or minf(walk.length,run.length)<.01:
		return false
	for i in sk.get_bone_count():
		var key:=String(sk.get_bone_name(i))
		var path:=NodePath(String(sk.name)+":"+key)
		var pair:=Vector2i(walk.find_track(path,Animation.TYPE_ROTATION_3D),run.find_track(path,Animation.TYPE_ROTATION_3D))
		if mini(pair.x,pair.y)<0 and key not in ["Root","Crown","Sword","Hand_L","Grip_L"]:
			return false
		tracks.append(pair)
	return true

func reset() -> void:
	previous=""
	amount=0.
	carry=0.
	source.clear()

func pose(actor,dt:float,vault:float,brace:float) -> void:
	var sk:Skeleton3D=actor.skeleton
	var rig=actor.motion
	var swing:bool=rig.state in ["attack","skill"]
	var locomotion:bool=rig.state in ["walk","run","idle"]
	var changed:bool=not previous.is_empty() and ((rig.state!=previous and not (locomotion and previous in ["walk","run","idle"])) or (not locomotion and rig.elapsed<last_elapsed))
	if changed:
		# Use the displayed pose, including a half-finished recovery, on interrupt.
		source.clear()
		for i in tracks.size():
			source.append(sk.get_bone_pose(i))
		blend_age=0.
		blend_time=minf(.14,rig.duration*.40) if swing else (.072 if rig.state=="hurt" else .135)
	last_elapsed=rig.elapsed
	previous=rig.state
	blend_age+=dt
	if rig.release_now or blend_age>=blend_time:
		source.clear()
	var mix:=smoothstep(0.,blend_time,blend_age) if not source.is_empty() else 1.
	# Preserve momentum across one short gap between movement snapshots.
	carry=.065 if rig.moving else maxf(0.,carry-dt)
	var travel:bool=locomotion and (rig.moving or carry>0.)
	amount=move_toward(amount,1. if travel else 0.,dt/(START if travel else STOP))
	if travel:
		sprint=move_toward(sprint,1. if rig.running else 0.,dt/CHANGE)
	var fast:=smoothstep(0.,1.,sprint)
	var weight:=smoothstep(0.,1.,amount)*(1.-smoothstep(0.,.65,maxf(vault,brace))) if locomotion else 0.
	if amount>0.:
		phase=fposmod(phase+dt*lerpf(1.16/walk.length,1.12/run.length,fast),1.)
	# Keep the established attack contact, face direction and hand sockets.
	# Do not add another procedural stride on top of the authored movement.
	var gait:float=rig.gait
	rig.gait=0.
	rig.pose(sk,vault,brace)
	rig.gait=gait
	# Let the torso and wrist finish the cut after the authoritative impact.
	var p:float=rig.progress()
	var follow:=smoothstep(.62,.74,p)*(1.-smoothstep(.74,.99,p)) if swing else 0.
	if weight<=0. and source.is_empty() and follow<=0.:
		return
	for i in tracks.size():
		var t:=sk.get_bone_pose(i)
		var pair:=tracks[i]
		if weight>0. and pair.x>=0 and pair.y>=0:
			var w:=walk.rotation_track_interpolate(pair.x,phase*walk.length)
			var r:=run.rotation_track_interpolate(pair.y,phase*run.length)
			var q:=w.slerp(r,fast)
			t.basis=Basis(t.basis.get_rotation_quaternion().slerp(q,weight))
		if follow>0.:
			match rig.channels[i]:
				"Chest": t.basis=Basis(Vector3.UP,-.11*follow)*t.basis
				"Head": t.basis=Basis(Vector3.UP,.09*follow)*t.basis
				"Arm_R": t.basis=Basis(Vector3.RIGHT,.21*follow)*t.basis
				"Elbow_R": t.basis=Basis(Vector3.RIGHT,.10*follow)*t.basis
				"Hand_R": t.basis=Basis(Vector3.BACK,-.16*follow)*t.basis
		if mix<1.:
			t=source[i].interpolate_with(t,mix)
		sk.set_bone_pose_position(i,t.origin)
		sk.set_bone_pose_rotation(i,t.basis.get_rotation_quaternion())
		var parent:int=rig.parents[i]
		rig.globals[i]=t if parent<0 else rig.globals[parent]*t
