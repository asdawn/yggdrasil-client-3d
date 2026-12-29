extends RefCounted
## Forged shells and their borders share a profile. Vertices are in local
## units so each cached shell fits the corresponding socket on all avatars.
enum { CUIRASS, PAULDRON, CUFF, TASSET, HANGING }
enum { FORGE, LEAF, ORBIT, DAWN, SHADOW }
const FIT := {"archer":LEAF,"wizard":ORBIT,"moon":DAWN,"assassin":SHADOW}
static var meshes := {}
# Each course ends at [height, radius, trim]. Overhanging lips catch the key.
const COURSES := [
	[[-.94,.74,0],[-.91,.79,1],[-.87,.8,1],[-.83,.78,0],[-.68,.82,0],
	 [-.645,.86,1],[-.61,.86,1],[-.57,.825,0],[-.40,.87,0],[-.25,.93,0],
	 [-.216,.97,1],[-.183,.98,1],[-.15,.955,0],[.09,1.,0],[.25,1.02,0],
	 [.43,.988,0],[.495,1.,1],[.532,.99,1],[.576,.956,0],[.756,.87,0],
	 [.806,.875,1],[.84,.87,1],[.87,.752,0]],
	# Three joint lips in one shoulder shell. Turn in under the arm and
	# close the crown so no bright open ring is visible from above.
	[[-.98,.51,0],[-.935,.885,0],[-.902,.935,1],[-.825,.93,1],[-.80,.909,0],
	 [-.555,.90,0],[-.519,.993,0],[-.475,1.,1],[-.412,.98,1],[-.25,.947,0],
	 [-.138,1.038,0],[-.095,1.05,1],[-.024,1.034,1],[.19,.967,0],[.45,.765,0],
	 [.618,.533,0],[.734,.227,0],[.815,.002,0]],
	[[-.925,.502,0],[-.89,.69,1],[-.81,.706,1],[-.76,.676,0],
	 [-.61,.699,0],[-.58,.738,1],[-.51,.747,0],[.109,.928,0],[.162,.984,0],
	 [.204,.98,1],[.248,.96,1],[.57,.991,0],[.714,1.037,0],[.76,1.052,1],
	 [.83,1.009,1],[.863,.546,0]],
	# On a swordsman's thigh the upper rim slips under the waist guard.
	[[-.90,.69,0],[-.84,.85,1],[-.78,.85,1],[-.72,.80,0],[-.11,.91,0],
	 [-.07,.95,1],[.01,.96,1],[.07,.91,0],[.48,.98,0],[.64,.92,0],[.83,.76,0]],
	# Narrow plates sit on the outside of a robe.
	[[-.92,.04,0],[-.71,.77,1],[-.64,.88,1],[-.61,.82,0],[-.42,.894,0],
	 [-.36,.979,1],[-.30,.95,0],[.03,.98,0],[.12,1.,1],[.185,1.,0],
	 [.713,.89,0],[.789,.92,1],[.846,.844,1],[.954,.003,0]]
]

static func point(piece: int,style: int,ring: Array,a: float,fit: int=FORGE) -> Vector3:
	var y: float=ring[0]
	var r: float=ring[1]
	var front := cos(a)
	var ridge := pow(absf(front),9.)
	match piece:
		CUIRASS:
			var crest:=pow(maxf(front,0.),6.)
			var waist:=smoothstep(-.96,-.31,y)
			var fall: float=[0.,.32,.39,.26][style]
			match fit:
				LEAF:
					# Meet the short back of the archer's collar without
					# lifting the point of the breastplate over the neckline.
					y+=smoothstep(.36,.89,y)*(.26-.14*front)*(1.-crest)
					y+=.062*sin(a*5.)*sin(a)*waist
					crest=pow(maxf(front,0.),3.)
				ORBIT:
					crest=pow(maxf(front,0.),2.)
					fall*=.69
				DAWN:
					crest=pow(maxf(front,0.),9.)
					y+=.086*sin(a*4.)*sin(a)*waist
				SHADOW:
					crest=pow(maxf(front,0.),4.)
					y+=.21*sin(a)*crest*waist
			# A narrow waist, high collar and swept courses across the ribs.
			y-=crest*lerpf(.105,fall,waist)
			y+=pow(absf(sin(a)),6.)*.086*maxf(0.,y)
			var breast:=smoothstep(-.42,.09,y)*(1.-smoothstep(.23,.79,y))
			var ridge_height:=.021 if style==3 else .048
			r+=maxf(0.,cos(a*12.))*ridge_height*breast
			var z:=front*r*(1.+.069*ridge+.081*(1.-waist))
			z-=front*(.13 if front>0. else .074)*smoothstep(.375,.877,y)
			return Vector3(sin(a)*r,y,z)
		PAULDRON:
			var rear:=maxf(0.,-front)
			var wing:=pow(absf(sin(a)),5.)
			var lower:=1.-smoothstep(-.48,.57,y)
			var sweep: float=[0.,.234,.441,.348][style]
			y+=.05*r*pow(absf(front),2.)-.28*ridge*lower
			y+=wing*r*(sweep*(1.-lower)-.165*lower)
			r+=wing*r*sweep*.27*smoothstep(-.27,.312,y)
			r+=r*maxf(0.,cos(a*(10. if style==2 else 8.)))*(.055 if style==1 else .029)
			# The high edges sit over the back of the deltoid, clear of
			# the neck, the casting hand and the archer's bowstring.
			var shoulder:=smoothstep(-.52,.23,y)
			match fit:
				LEAF:
					y+=r*(.44*wing+.32*rear)*shoulder
					y-=r*lower*pow(maxf(cos(a*5.),0.),4.)*.22
					return Vector3(sin(a)*r,y,front*r*(1.+.26*shoulder*rear))
				ORBIT:
					y=y*.85+r*(.098*rear+.064)
					r*=1.+.11*shoulder*r
				DAWN:
					y+=r*(.36*wing+.51*rear)*shoulder
					y+=r*.1*maxf(0.,cos(6.*a))*shoulder
					r*=1.+.18*wing*shoulder
				SHADOW:
					y=y*.94+rear*r*.31
					return Vector3(sin(a)*r,y,front*r*(1.+.53*rear*shoulder))
		HANGING:
			y-=ridge*.144*r*(1.-y)
			r+=.14*r*ridge
		CUFF, TASSET:
			var lip:=.244 if piece==CUFF else .038
			var flare:=.78 if style==3 else 1.
			var peak:=pow(maxf(0.,front),8.)
			var top:=smoothstep(-.02,.19,y)
			y+=peak*flare*lerpf(-.149,lip,top)
			r+=peak*.068
			r+=.03*maxf(0.,cos(a*8.))
	return Vector3(sin(a)*r,y,front*r)

# Two sloped facets form a raised rib. All runs are emitted into the trim
# surface, so item tint and enchantment overlays still use the same batches.
static func flute(surface: SurfaceTool,piece: int,style: int,path: Array,scale: float,fit: int=FORGE) -> void:
	var rows: Array=COURSES[piece]
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	for stop in path:
		var j: int=stop[0]
		var a: float=stop[1]
		var along:=point(piece,style,rows[j+1],a,fit)-point(piece,style,rows[j-1],a,fit)
		var around:=point(piece,style,rows[j],a+.1,fit)-point(piece,style,rows[j],a-.1,fit)
		var normal:=around.cross(along).normalized()
		points.append(point(piece,style,rows[j],a,fit)+(.034 if piece==CUIRASS else .021)*normal)
		normals.append(normal)
	# Use the same cross section for the end of one segment and start
	# of the next. A bend in a rib should not leave a V-shaped hole.
	var tangents:=PackedVector3Array()
	for i in points.size():
		var delta:=points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]
		tangents.append(delta.cross(normals[i]).normalized())
	for i in range(1,points.size()):
		for flank in [-1.,1.]:
			for corner in [0,2,1,2,3,1]:
				var index:=i-1+floori(corner*.5)
				var out:=normals[index]
				var tangent:=tangents[index]
				var amount: float=(corner%2)+minf(flank,0.)
				var width: float=scale*path[index][2]
				surface.set_color(Color(.97,.97,.97) if amount==0. else Color(.63,.61,.56))
				surface.set_normal((out+tangent*.56*flank).normalized())
				surface.add_vertex(points[index]+width*(tangent*amount+out*.64*(1.-absf(amount))))

# Each pattern uses the course and column of the underlying plate.
# Repeat each half around the breast seam or shoulder centre, except for
# the off-centre set of slashes on the assassin's chest.
const BREAST := {
	LEAF:[
		[[12,.12,.21],[12,1.,.96],[13,2.,1.32],[15,3.,1.3],[18,3.,.69],[19,4.,.08]],
		[[14,.28,.13],[15,1.,1.26],[18,1.,.89],[19,2.,.08]],
		[[13,2.,.61],[14,3.,.92],[14,4.,.08]]],
	ORBIT:[
		[[8,.02,.14],[10,1.,.62],[13,2.,.95],[15,2.,1.17],[18,1.,.78],[19,.02,.24]],
		[[12,.31,.14],[13,1.,.89],[14,1.,.78],[15,.31,.12]],
		[[13,2.,.21],[13,3.,1.32],[13,4.,.08]]],
	DAWN:[
		[[8,.03,.08],[11,.34,1.03],[14,.57,1.12],[18,1.,.87],[19,1.,.11]],
		[[13,.46,.26],[14,1.,1.01],[15,2.,1.17],[18,2.,.91],[19,3.,.13]],
		[[12,.31,.12],[13,1.,1.01],[14,2.,1.12],[15,3.,.52],[16,4.,.08]],
		[[10,.46,.22],[12,1.,.92],[13,2.,1.03],[14,3.,.12]]],
	SHADOW:[
		[[8,-3.,.12],[9,-2.,.99],[11,-1.,1.11],[14,0.,1.33],[15,1.,1.5],[18,2.,1.12],[19,3.,.11]],
		[[6,-3.,.17],[8,-2.,1.04],[9,-1.,1.37],[11,0.,1.16],[13,1.,1.01],[14,2.,.92],[15,3.,.09]]]
}
const SHOULDER := {
	LEAF:[
		[[6,0.,.14],[10,1.,1.15],[13,2.,1.36],[14,3.,1.1],[14,4.,.15]],
		[[11,.04,.34],[13,1.,1.11],[14,1.,1.01],[15,2.,1.21],[15,3.,.14]],
		[[13,2.,.3],[14,2.,1.14],[15,1.,.11]],
		[[13,4.,.15],[14,5.,1.12],[15,5.,1.31],[16,4.,.67],[16,2.,.09]],
		[[11,7.,.14],[14,7.,1.26],[15,6.,.12]]],
	ORBIT:[
		[[10,.01,.33],[12,1.,1.01],[13,2.,1.06],[14,2.,.87],[15,1.,.87],[15,.01,.33]],
		[[13,2.,.13],[13,3.,1.04],[13,4.,1.4],[13,5.,1.21],[13,6.,.12]],
		[[15,.01,.93],[15,1.,.92],[15,2.,.92],[15,3.,.92],[15,4.,.92],
		[15,5.,.92],[15,6.,.92],[15,7.,.92],[15,7.99,.92]],
		[[13,4.,.11],[14,4.,1.27],[15,4.,1.04],[16,4.,.08]]],
	DAWN:[
		[[10,.04,.29],[12,1.,1.15],[13,2.,1.36],[14,3.,1.27],[15,3.,.08]],
		[[11,.04,.21],[13,1.,1.24],[14,1.,1.37],[15,2.,1.08],[16,2.,.14]],
		[[13,2.,.41],[14,3.,1.41],[14,4.,1.18],[14,5.,.12]],
		[[11,6.,.16],[14,5.,1.34],[15,4.,1.05],[16,4.,.08]],
		[[11,7.98,.16],[13,7.,1.22],[14,6.,1.31],[15,5.,.09]]],
	SHADOW:[
		[[6,0.,.21],[10,1.,.66],[12,2.,1.14],[13,3.,1.14],[13,4.,.11]],
		[[11,0.,.2],[13,1.,1.16],[14,2.,1.17],[14,3.,.16]],
		[[13,3.,.12],[14,4.,1.03],[15,5.,.91],[15,6.,.14]],
		[[13,4.,.16],[14,5.,1.01],[14,6.,.96],[13,7.,.12]]]
}

static func emboss(surface: SurfaceTool,piece: int,style: int,fit: int) -> void:
	var wide:=.047 if style==1 else .038
	if fit!=FORGE:
		var arm:=piece==PAULDRON
		var patterns: Array=SHOULDER[fit] if arm else BREAST[fit]
		var step:=TAU/(16 if arm else 24)
		for sign_ in [-1.,1.] if arm or fit!=SHADOW else [1.]:
			for path in patterns:
				var run: Array=[]
				for stop in path:
					run.append([stop[0],sign_*stop[1]*step,stop[2]])
				flute(surface,piece,style,run,wide*(1.61 if arm else .97),fit)
		return
	if piece==CUIRASS:
		for sign_ in [-1.,1.]:
			flute(surface,piece,style,[[15,.057*sign_,.38],[15,.263*sign_,.88],
				[15,.524*sign_,1.11],[15,.785*sign_,.64],[15,1.047*sign_,.08]],wide)
			flute(surface,piece,style,[[14,.069*sign_,.17],[14,.263*sign_,.78],
				[14,.524*sign_,.92],[13,.785*sign_,.11]],wide)
			if style==2:
				flute(surface,piece,style,[[13,.045*sign_,.12],[13,.262*sign_,.72],
					[13,.524*sign_,.08]],wide)
	elif piece==CUFF or piece==TASSET:
		for sign_ in [-1.,1.]:
			flute(surface,piece,style,[[2,.031*sign_,.17],[4,.524*sign_,1.21],
				[7,.524*sign_,1.16],[8,1.047*sign_,.07]],wide*1.4)
	elif piece==PAULDRON:
		for sign_ in [-1.,1.]:
			flute(surface,piece,style,[[12,1.571*sign_,.22],[14,1.571*sign_,.87],
				[15,1.964*sign_,1.36],[15,2.356*sign_,1.1],[14,2.749*sign_,.09]],wide*1.46)
			flute(surface,piece,style,[[10,.04*sign_,.28],[12,.392*sign_,.89],
				[13,.785*sign_,1.39],[14,.785*sign_,1.21],[15,.393*sign_,.68],
				[16,.03*sign_,.07]],wide*1.3)
		flute(surface,piece,style,[[11,0.,.09],[13,0.,1.4],[14,0.,.89],[15,0.,.17]],wide*1.7)

# Shading wraps around a course but never across a raised lip. Both faces
# of a seam use the same sampled profile, so the edging cannot float free.
static func mesh(piece: int,style: int,fit: int=FORGE) -> ArrayMesh:
	if piece not in [CUIRASS,PAULDRON]:
		fit=FORGE
	var id := Vector3i(piece,style,fit)
	if meshes.has(id):
		return meshes[id]
	var rows: Array=COURSES[piece]
	var built := ArrayMesh.new()
	var sides:=24 if piece==CUIRASS else 16 if piece==PAULDRON else 12
	var surfaces: Array[SurfaceTool]=[SurfaceTool.new(),SurfaceTool.new()]
	for surface in surfaces:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bottom := PackedVector3Array()
	for i in rows.size():
		var top := PackedVector3Array()
		for j in sides:
			top.append(point(piece,style,rows[i],TAU*j/sides,fit))
		if i>0:
			var tone: int=rows[i][2]
			var surface: SurfaceTool=surfaces[tone]
			var normals := PackedVector3Array()
			for j in sides:
				var right := (j+1)%sides
				var tangent := top[right]+bottom[right]-top[j-1]-bottom[j-1]
				normals.append(tangent.cross(top[j]-bottom[j]).normalized())
			var shade_under: bool= i+1<rows.size() and rows[i+1][2]==1
			var shade_over: bool= rows[i-1][2]==1
			var low := .51 if shade_over and tone==0 else .92
			var high := .72 if shade_under and tone==0 else 1.
			for j in sides:
				var k := (j+1)%sides
				for v in [j,j+sides,k,k,j+sides,k+sides]:
					var col: int=v%sides
					var lumen := high if v>=sides else low
					surface.set_color(Color(lumen,lumen,lumen))
					surface.set_normal(normals[col])
					surface.add_vertex(top[col] if v>=sides else bottom[col])
		if piece in [PAULDRON,HANGING] and (i==0 or i==rows.size()-1):
			var normal:=Vector3.DOWN if i==0 else Vector3.UP
			var middle:=Vector3(0.,float(rows[i][0]),0.)
			for j in sides:
				var k: int=(j+1)%sides
				for vertex in [middle,top[j],top[k]] if i==0 else [middle,top[k],top[j]]:
					surfaces[0].set_normal(normal)
					surfaces[0].set_color(Color(.63,.63,.63))
					surfaces[0].add_vertex(vertex)
		bottom=top
	emboss(surfaces[1],piece,style,fit)
	for surface in surfaces:
		surface.index()
		surface.commit(built)
	meshes[id]=built
	return built
