shader_type spatial;
render_mode specular_disabled;
// Der Boden jedes Planeten. Farben, Wellen, Risse und Glut kommen aus welten.gd.
uniform sampler2D flecken:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 decke1:source_color;
uniform vec3 decke2:source_color;
uniform vec3 karg1:source_color;
uniform vec3 karg2:source_color;
uniform vec3 fels:source_color;
uniform vec3 glut:source_color;
uniform vec3 dunst:source_color;
// So viel größer als das kleinste Feld
uniform float weit=0.0;
// Gräben schneiden hier ein Loch, siehe graben.gd
uniform sampler2D graben:filter_linear,repeat_disable,hint_default_white;
uniform float graben_weit=1.0;
uniform float kahl=0.0;     // 0 bewachsen, 1 überall nackter Boden
uniform float wellen=0.0;   // Windwellen im Sand oder Schnee
uniform float risse=0.0;    // aufgeplatzter Boden
uniform float hitze=0.0;    // die Risse glühen
uniform float glitzern=0.0; // Schnee, Salz, Metall
uniform float offset=0.0;
// Befall der Mutanten: überall Flecken, dicht um jede Spore (Ort x, z und Reichweite), siehe brut.gd
global uniform float befall;
uniform vec4 herde[5];
varying vec3 ort;
varying vec3 norm;
void vertex(){
	ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	norm=NORMAL;
}
float flach(vec2 p){ return texture(flecken,p*.17).r*.85+texture(flecken,p*.6+.3).r*.15; }
void fragment(){
	vec2 p=ort.xz;
	if (texture(graben,p/(2.0*graben_weit)+.5).r<.5) discard;
	mat2 turn=mat2(vec2(.8,.6),vec2(-.6,.8));
	float huge=texture(flecken,p*.0052+offset).r;
	float a=texture(flecken,p*.014+offset).r;
	float b=texture(flecken,p*.054).r;
	float kies=texture(flecken,turn*p*.48).r;
	float fein=texture(flecken,p*2.9).r;
	float away=length(ort-CAMERA_POSITION_WORLD);
	float dicht=1.0-smoothstep(25.0,90.0,away);
	float dry=smoothstep(.54,.76,.67*a+.32*b+.16*(kies-.5)+.22*(fein-.5)+kahl*.5);
	vec3 cover=mix(decke1,decke2,clamp(b*.75+(huge-.5)*1.3+.12,0.0,1.0));
	vec3 bare=mix(karg1,karg2,clamp(b*.8+(huge-.5)*.9+.1,0.0,1.0));
	float zug=p.x*1.9+p.y*1.05+11.0*a+6.0*b;
	float rib=(sin(zug)*.7+sin(zug*.37+4.0*huge)*.6)*wellen*smoothstep(.30,.55,huge*.5+b*.5);
	vec3 c=mix(cover,bare,dry)*(.36+.30*kies+.28*fein)*(1.0+.10*rib);
	// Große helle und dunkle Flächen nehmen der Ebene das Gleichförmige.
	c*=.80+.42*huge;
	// Risse
	float net=min(abs(a-.5)*1.6,abs(texture(flecken,turn*p*.031+.3).r-.5));
	// In der Ferne werden die Risse breiter und matter, sonst flimmern sie.
	float soft_=.006+.012*risse*b+fwidth(net)*.9;
	float gap=(1.0-smoothstep(.0,soft_,net))*(1.0-.75*smoothstep(50.0,140.0,away));
	gap*=smoothstep(.44,.62,huge*.6+b*.4)*min(1.0,risse*1.5);
	float rim=1.0-smoothstep(.0,.05,net);
	c*=1.0-.75*gap-.30*rim*risse;
	float brut=0.0;
	float glimm=0.0;
	if(befall>0.0){
		for(int i=0;i<5;i++){
			float weg=length(p-herde[i].xy)/max(herde[i].z,.1);
			brut=max(brut,(1.0-smoothstep(.72,1.0,weg+(b-.5)*.8+(a-.5)*.5))*step(1.0,herde[i].z));
		}
		brut=max(brut,smoothstep(.0,.07,huge*.5+a*.3+b*.2-.72+befall*.34));
		float ader=min(abs(texture(flecken,p*.021+.13).r-.5),abs(texture(flecken,turn*p*.037+.6).r-.5));
		float strang=1.0-smoothstep(.006,.030,ader);
		vec3 fleisch=mix(vec3(.060,.018,.036),vec3(.170,.048,.075),kies*.7+b*.4)*(.65+.7*fein);
		fleisch=mix(fleisch,vec3(.30,.085,.13),strang*.8);
		c=mix(c,fleisch,brut*.94);
		gap*=1.0-brut;
		glimm=brut*(1.0-smoothstep(.0,.007+fwidth(ader),ader))*(.5+.5*sin(TIME*1.3+a*30.0))*(1.0-smoothstep(60.0,150.0,away));
	}
	// Steile Hänge zeigen nackten Fels in Schichten.
	float steep=1.0-smoothstep(.72,.93,normalize(norm).y+.12*(b-.5));
	vec3 stone=fels*(.30+.35*kies+.35*texture(flecken,vec2(ort.y*.09,p.x*.006+p.y*.006)).r);
	c=mix(c,stone,steep);
	gap*=1.0-steep;
	float fern=max(smoothstep(190.0+weit,325.0+weit,away),smoothstep(225.0+weit,330.0+weit,length(p)));
	// Kleine Buckel, damit das Licht etwas zu greifen hat.
	vec2 e=vec2(.5,0.0);
	float h=flach(p);
	vec2 tilt=vec2(h-flach(p+e.xy),h-flach(p+e.yx))*(.50+.35*wellen)*dicht;
	tilt.x+=cos(zug)*.10*wellen*dicht;
	NORMAL=normalize((VIEW_MATRIX*vec4(normalize(norm+vec3(tilt.x,0.0,tilt.y)),0.0)).xyz);
	float spark=step(.80,texture(flecken,p*7.3).r)*step(.62,texture(flecken,p*5.1+VIEW.xy*.6).r)*glitzern*dicht;
	ALBEDO=mix(c,vec3(0.0),fern)+spark*.35;
	float puls=.75+.25*sin(TIME*.7+a*20.0);
	EMISSION=vec3(.34,.55,.07)*glimm*.55*(1.0-fern)+glut*hitze*(gap*2.6*puls+rim*rim*.20*smoothstep(.45,.6,huge))*(1.0-fern)+dunst*fern;
	ROUGHNESS=.96;
}
