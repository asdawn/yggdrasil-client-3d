// The gate follows the east-west road. The upper chambers turn through
// ninety degrees, with a brass-bound dais centred in the fighting arena.
void tower_paving(vec2 p, vec3 stone, float wear, float grain,
		inout vec3 base, inout vec3 relief, inout float rough, inout float trim) {
	bool upper=storey>0.;
	vec2 q=upper?p-vec2(24.5,-26.5):vec2(p.y+lanes.x,p.x-22.5);
	float axis=abs(q.x);
	float rail=upper?5.64:2.47;
	float band=abs(axis-rail);
	vec2 dial=q*(4.75/max(.1,dais_radius));
	float r=length(dial);
	float aisle=1.-smoothstep(rail+.4,rail+.49,axis);
	vec3 facing=vec3(.52,.64,.83);
	if(upper)facing=storey<4.?vec3(.37,.58,.67):(storey<8.?vec3(.52,.46,.76):vec3(.61,.45,.44));
	// The riven stone at the edges catches less light than the centre.
	vec3 worn=mix(base,stone*.76,.39+wear*.25);
	base=mix(worn*facing*.73,base*facing,aisle);

	// Inset slabs flank a narrow row of alternating bronze diamonds.
	float row=abs(fract(q.y*.54)-.5)*1.852;
	float panel=1.-smoothstep(.404,.448,band);
	float lozenge=band+row*.72;
	float cut=max(line(row-.92,.016),line(band-.399,.032));
	float gilt=line(abs(axis-rail)-.307,.018)+line(band-.373,.012);
	gilt+=line(lozenge-.216,.022)+.7*line(lozenge,.074);
	gilt+=line(band,.012)*smoothstep(.32,.36,row);
	base=mix(base,vec3(.034,.058,.084)*(.65+2.*stone.g)*(1.-.71*cut),panel);
	trim=gilt*panel;
	relief*=1.-.73*panel;
	rough=mix(rough,.42,panel);

	if(upper && dais_radius>1.2 && r<4.76){
		float a=atan(q.y,q.x+.0001);
		float da=abs(fract(a*3.819719+.5)-.5);
		float spoke=line(da*r,.029);
		float seal=1.-smoothstep(4.68,4.75,r);
		float rim=line(r-4.32,.38);
		float apron=line(r-3.44,.45);
		float shadow=max(line(abs(r-4.32)-.39,.025),line(r-2.98,.027));
		shadow=max(shadow,spoke*max(rim,apron));
		vec3 slate=mix(vec3(.057,.073,.105),vec3(.113,.123,.149),.42*rim+.53*apron+.28*da);
		slate*=facing*1.42*(.44+2.16*stone.g+.36*grain);
		slate*=1.-.58*shadow;
		base=mix(base,slate,seal);
		relief*=1.-.73*seal;
		rough=mix(rough,.38+.15*grain,seal);
		float glyph=sigil(dial*.62,4.+mod(storey,4.));
		float studs=line(r-4.54,.028)+line(r-4.629,.014);
		float keystone=line(abs(r-3.45)+da*.54-.197,.017);
		trim=clamp(.94*glyph+.78*studs+.52*keystone,0.,1.);
	}
	// The engravings are part of the floor. Combat telegraphs remain brighter.
	trim*=.58+.42*smoothstep(.15,.44,wear+.2*grain);
}
