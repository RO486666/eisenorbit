extends RefCounted
## Alle Befehlssymbole: gefüllte kleine Bilder in zwei Stahltönen mit einer Signalfarbe je Art.
## Orange ist Feuer und Munition, Blau Bewegung und Haltung, Grün Hilfe und Technik, Gold Bauen.
## Platzhalter: L hell, D dunkel, A Signalfarbe, H Signalfarbe hell. Feld 32 mal 32.

const FIRE=["#ff8a3c","#ffd08a"]
const MOVE=["#3fb4ff","#a9e2ff"]
const AID=["#3fcf8e","#b4f5d3"]
const BUILD=["#e0ae45","#ffe09a"]

const MAN='<circle cx="%s" cy="%s" r="3.1" fill="L"/>'
const SHELL='<path d="M3 11H17C23 11 28 14 30 16C28 18 23 21 17 21H3Z" fill="A"/><path d="M3 11H17C23 11 28 14 30 16H3Z" fill="H"/><path d="M3 11H8V21H3Z" fill="L"/><path d="M10 11H12V21H10Z" fill="D"/>'

const ART={
	"HE":[FIRE,'<path d="M16 1L19.5 9L27 4.5L24.5 13L31 16L24.5 19L27 27.5L19.5 23L16 31L12.5 23L5 27.5L7.5 19L1 16L7.5 13L5 4.5L12.5 9Z" fill="A"/><path d="M16 7L18 12.5L23.5 10.5L21 16L23.5 21.500L18 19.500L16 25L14 19.500L8.5 21.500L11 16L8.5 10.5L14 12.5Z" fill="H"/><circle cx="16" cy="16" r="3" fill="#fff8e6"/>'],
	"AT":[FIRE,'<path d="M1 12H15L29 16L15 20H1Z" fill="L"/><path d="M1 16H29L15 20H1Z" fill="D"/><path d="M15 12L29 16L15 20Z" fill="A"/><path d="M15 12L29 16H15Z" fill="H"/><path d="M1 7L7 12H1Z M1 25L7 20H1Z" fill="A"/><path d="M26 4V11 M26 21V28" stroke="L" stroke-width="2.4"/>'],
	"ATX":[["#4fe3ff","#c9f8ff"],'<path d="M3 29L20 12L24 16L9 31Z" fill="D"/><path d="M1 27L18 8L24 14L5 31Z" fill="A"/><path d="M3 27L18 11L21 14L5 29Z" fill="H"/><path d="M20 4L28 12L30 2Z" fill="L"/><path d="M15 3L17 7 M29 16L25 15 M10 7L14 9 M25 22L23 18" stroke="H" stroke-width="2"/>'],
	"tank_mg":[FIRE,'<path d="M2 9H14V7H18V9H30V12H18V16H2Z" fill="L"/><path d="M2 13H18V16H2Z" fill="D"/><path d="M7 16H12L10 23H5Z" fill="D"/><path d="M13 17H29V25H13Z" fill="D"/><path d="M15 18.500H17.500V23.500H15Z M19.500 18.500H22V23.500H19.500Z M24 18.500H26.500V23.500H24Z" fill="A"/><path d="M28 5L31 3 M29 15L31 17" stroke="H" stroke-width="2"/>'],
	"mg_hold":[FIRE,'<path d="M2 9H14V7H18V9H30V12H18V16H2Z" fill="L"/><path d="M2 13H18V16H2Z" fill="D"/><path d="M7 16H12L10 23H5Z" fill="D"/><circle cx="22" cy="22" r="8" fill="#e2483d"/><path d="M17.500 20.500H26.500V23.500H17.500Z" fill="#fff"/>'],
	"artillery":[FIRE,'<path d="M10 20L25 3L29 6L16 23Z" fill="L"/><path d="M13 21L27 5L29 6L16 23Z" fill="D"/><path d="M2 27H22L19 21H8Z" fill="D"/><circle cx="11" cy="24" r="5.500" fill="L"/><circle cx="11" cy="24" r="2.600" fill="D"/><path d="M1 28H31V30H1Z" fill="A"/><path d="M24 24L26 17L28 24L31 26H21Z" fill="A"/>'],
	"cannon":[FIRE,'<path d="M16 3A13 13 0 1 0 16.01 3Z M16 6.500A9.500 9.500 0 1 1 15.990 6.500Z" fill="A" fill-rule="evenodd"/><path d="M14.800 0H17.200V9H14.800Z M14.800 23H17.200V32H14.800Z M0 14.800H9V17.200H0Z M23 14.800H32V17.200H23Z" fill="L"/><circle cx="16" cy="16" r="2.600" fill="H"/>'],
	"pilot":[MOVE,'<path d="M16 2A14 14 0 1 0 16.01 2Z M16 6A10 10 0 1 1 15.990 6Z" fill="L" fill-rule="evenodd"/><path d="M5 13H27V17H21L18 27H14L11 17H5Z" fill="A"/><path d="M5 13H27V15H5Z" fill="H"/><circle cx="16" cy="16" r="3.400" fill="D"/>'],
	"screen":[["#9fb4c4","#e8f2f8"],'<path d="M8 26C1 26 0 17 7 16C7 8 17 6 20 12C27 10 32 16 29 21C29 25 26 26 24 26Z" fill="A"/><path d="M8 23C4 23 4 18 9 18C10 11 17 10 19 15C25 13 28 18 26 21Z" fill="H"/><path d="M5 29H27" stroke="A" stroke-width="2.400"/><path d="M4 5L8 9 M12 2L13 6" stroke="L" stroke-width="2.400"/>'],
	"smoke":[["#9fb4c4","#e8f2f8"],'<path d="M10 17H20V30H10Z" fill="D"/><path d="M10 17H14V30H10Z" fill="L"/><path d="M10 21H20V24H10Z" fill="A"/><path d="M7 14C2 14 2 7 8 7C9 1 18 1 19 6C25 4 30 10 26 14Z" fill="H"/><path d="M9 14C6 14 6 11 10 10C14 12 19 13 26 14Z" fill="A"/>'],
	"reverse":[MOVE,'<path d="M10 3H22V17H10Z" fill="D"/><path d="M7 3H10V19H7Z M22 3H25V19H22Z" fill="L"/><path d="M15 0H17V9H15Z" fill="L"/><circle cx="16" cy="10" r="3.600" fill="L"/><path d="M16 31L6 22H12V18H20V22H26Z" fill="A"/><path d="M16 31L6 22H12V18H16Z" fill="H"/>'],
	"forward":[MOVE,'<path d="M10 15H22V29H10Z" fill="D"/><path d="M7 13H10V29H7Z M22 13H25V29H22Z" fill="L"/><circle cx="16" cy="23" r="3.600" fill="L"/><path d="M16 1L26 10H20V15H12V10H6Z" fill="A"/><path d="M16 1V15H12V10H6Z" fill="H"/>'],
	"hatch":[MOVE,'<path d="M3 23H29L26 30H6Z" fill="D"/><path d="M5 20H27V24H5Z" fill="L"/><path d="M3 9L13 18L11 20L1 12Z" fill="L"/><circle cx="19" cy="5" r="3.200" fill="H"/><path d="M14 20V13C14 9 24 9 24 13V20Z" fill="A"/><path d="M14 20V13C14 10 19 10 19 10V20Z" fill="H"/>'],
	"hatch_in":[MOVE,'<path d="M3 23H29L26 30H6Z" fill="D"/><path d="M5 20H12V24H5Z M20 20H27V24H20Z" fill="L"/><path d="M3 9L10 17L8 20L1 12Z" fill="L"/><path d="M16 20L8 12H13V2H19V12H24Z" fill="A"/><path d="M16 20L8 12H13V2H16Z" fill="H"/>'],
	"service":[AID,'<path d="M3 27L16 14C14 8 18 2 25 3L21 7L22 11L26 12L30 8C31 15 25 19 19 17L6 30Z" fill="L"/><path d="M4.500 28.500L17.500 15.500L19 17L6 30Z" fill="D"/><path d="M4 3L9 5L11 9L24 22L29 26L26 29L22 24L9 11L5 9Z" fill="A"/><path d="M4 3L9 5L11 9L24 22L22 24L9 11L5 9Z" fill="H"/>'],
	"cargo":[BUILD,'<path d="M3 12L16 7L29 12V25L16 31L3 25Z" fill="D"/><path d="M3 12L16 17V31L3 25Z" fill="A"/><path d="M3 12L16 7L29 12L16 17Z" fill="H"/><path d="M16 17L29 12V25L16 31Z" fill="A" opacity=".62"/><path d="M8 10L21 15V20L23 19V14L10 9Z" fill="L"/><path d="M16 1V6 M13 3L16 0L19 3" stroke="L" stroke-width="2" fill="none"/>'],
	"cover":[MOVE,'<path d="M16 1L28 5V15C28 23 22 28 16 31C10 28 4 23 4 15V5Z" fill="L"/><path d="M16 4L25 7V15C25 21 21 25 16 28Z" fill="A"/><path d="M16 4L7 7V15C7 21 11 25 16 28Z" fill="H"/><path d="M9 15H23V18H9Z" fill="D"/>'],
	"crouch":[MOVE,'<circle cx="15" cy="6" r="4" fill="H"/><path d="M11 10L19 11L21 17L14 19L21 22L20 30H16V25L8 21Z" fill="L"/><path d="M8 21L13 23L9 30H2L6 26Z" fill="D"/><path d="M14 13L30 11V14L16 17Z" fill="A"/>'],
	"stand":[MOVE,'<circle cx="15" cy="4.500" r="3.800" fill="H"/><path d="M10 9H20L21 18H19L20 31H16L15 21L13 31H9L11 18H9Z" fill="L"/><path d="M15 9H20L21 18H19L20 31H16L15 21Z" fill="D"/><path d="M11 12L30 10V13L12 16Z" fill="A"/>'],
	"prone":[MOVE,'<circle cx="23" cy="13" r="3.800" fill="H"/><path d="M1 22L14 17L21 16L23 20L14 23L2 26Z" fill="L"/><path d="M1 24L14 20L23 20L14 23L2 26Z" fill="D"/><path d="M19 17H32V20H19Z" fill="A"/><path d="M1 28H31V30H1Z" fill="D"/>'],
	"fire":[FIRE,'<path d="M2 12H17V10H21V12H29V15H21V19H16L14 25H9L11 19H8L3 23Z" fill="L"/><path d="M26 3L28 7L32 6L30 10" fill="A"/><path d="M4 2L30 28L28 30L2 4Z" fill="#e2483d"/>'],
	"fire_free":[FIRE,'<path d="M1 14H15V12H19V14H25V17H19V21H14L12 27H7L9 21H6L1 25Z" fill="L"/><path d="M26 15.500L31 10L29.500 14.500L32 15.500L29.500 16.500L31 21Z" fill="A"/><path d="M20 8L24 4 M25 9L27 5" stroke="H" stroke-width="2"/>'],
	"auto":[FIRE,'<path d="M2 4H13C18 4 21 6 22 7C21 8 18 10 13 10H2Z M10 13H21C26 13 29 15 30 16C29 17 26 19 21 19H10Z M2 22H13C18 22 21 24 22 25C21 26 18 28 13 28H2Z" fill="A"/><path d="M2 4H13C18 4 21 6 22 7H2Z M10 13H21C26 13 29 15 30 16H10Z M2 22H13C18 22 21 24 22 25H2Z" fill="H"/><path d="M2 4H5V10H2Z M10 13H13V19H10Z M2 22H5V28H2Z" fill="L"/>'],
	"grenade":[FIRE,'<path d="M10 13H22L26 18V25L21 31H11L6 25V18Z" fill="#5f7d4c"/><path d="M10 13H16V31H11L6 25V18Z" fill="#86a86b"/><path d="M6 20H26V22H6Z M15 13H17V31H15Z" fill="#33472b"/><path d="M12 7H20V13H12Z" fill="L"/><path d="M19 7H24L29 14L27 16L22 10H19Z" fill="D"/><circle cx="9" cy="6" r="3.500" fill="none" stroke="A" stroke-width="2.200"/>'],
	"incendiary":[FIRE,'<path d="M17 1C19 8 27 12 26 21C26 27 21 31 16 31C10 31 5 27 6 20C6 16 9 14 10 10C12 12 12 14 13 15C16 11 17 6 17 1Z" fill="A"/><path d="M17 12C18 17 22 18 21 24C21 27 19 29 16 29C12 29 10 26 11 22C12 20 13 20 14 18C15 19 15 20 15 21C17 18 17 15 17 12Z" fill="H"/><path d="M16 21C18 24 18 25 18 26C18 28 14 28 14 26C14 24 15 23 16 21Z" fill="#fff8e6"/>'],
	"bandage":[AID,'<path d="M3 6H29V28H3Z" fill="L"/><path d="M3 20H29V28H3Z" fill="D"/><path d="M11 6V2H21V6H18.500V4.500H13.500V6Z" fill="D"/><path d="M13 9H19V14H24V20H19V25H13V20H8V14H13Z" fill="#e2483d"/>'],
	"medic":[AID,'<path d="M12 2H20V12H30V20H20V30H12V20H2V12H12Z" fill="A"/><path d="M12 2H20V12H12Z M2 12H30V16H2Z" fill="H"/>'],
	"wounded":[AID,'<circle cx="16" cy="16" r="15" fill="#fff"/><circle cx="16" cy="16" r="12.500" fill="#e2483d"/><path d="M13 7H19V13H25V19H19V25H13V19H7V13H13Z" fill="#fff"/>'],
	"rescue":[AID,'<path d="M2 17H30V20H2Z" fill="A"/><path d="M4 20H7V28H4Z M25 20H28V28H25Z" fill="D"/><circle cx="7" cy="13" r="3.200" fill="H"/><path d="M11 12H27V16H11Z" fill="L"/><path d="M15 1H18V4H21V7H18V10H15V7H12V4H15Z" fill="#e2483d"/>'],
	"group":[MOVE,'<circle cx="16" cy="6" r="4" fill="H"/><path d="M9 23V14C9 10 23 10 23 14V23Z" fill="A"/><circle cx="6" cy="11" r="3.200" fill="L"/><path d="M1 26V18C1 15 8 15 8 17V26Z" fill="L"/><circle cx="26" cy="11" r="3.200" fill="L"/><path d="M24 26V17C24 15 31 15 31 18V26Z" fill="L"/><path d="M1 28H31V30H1Z" fill="H"/>'],
	"split":[MOVE,'<circle cx="8" cy="8" r="4" fill="H"/><path d="M2 24V16C2 12 14 12 14 16V24Z" fill="A"/><circle cx="24" cy="8" r="4" fill="L"/><path d="M18 24V16C18 12 30 12 30 16V24Z" fill="L"/><path d="M16 2V30" stroke="H" stroke-width="2" stroke-dasharray="3 3"/>'],
	"ride":[MOVE,'<path d="M2 22H30L27 29H5Z" fill="D"/><circle cx="8" cy="26" r="2" fill="L"/><circle cx="16" cy="26" r="2" fill="L"/><circle cx="24" cy="26" r="2" fill="L"/><path d="M5 17H25L29 22H3Z" fill="L"/><path d="M15 15L8 8H12V1H18V8H22Z" fill="A"/><path d="M15 15L8 8H12V1H15Z" fill="H"/>'],
	"sacks":[BUILD,'<path d="M2 22H15V29H2Z M17 22H30V29H17Z" fill="A"/><path d="M9 14H23V21H9Z" fill="A"/><path d="M2 22H15V25H2Z M17 22H30V25H17Z M9 14H23V17H9Z" fill="H"/><path d="M8 22V29 M24 22V29 M16 14V21" stroke="D" stroke-width="1.400"/><path d="M14.500 2H17.500V5.500H21V8.500H17.500V12H14.500V8.500H11V5.500H14.500Z" fill="L"/>'],
	"nest":[BUILD,'<path d="M5 11H17V9H21V11H31V14H21V17H5Z" fill="L"/><path d="M11 17H15L13 23H9Z" fill="D"/><path d="M1 22H12V29H1Z M13 22H23V29H13Z M24 22H31V29H24Z" fill="A"/><path d="M1 22H12V25H1Z M13 22H23V25H13Z M24 22H31V25H24Z" fill="H"/>'],
	"trench":[BUILD,'<path d="M0 17H9L12 27H20L23 17H32V32H0Z" fill="#8a6a3c"/><path d="M0 17H9L10 20H0Z M22 20L23 17H32V20Z" fill="A"/><path d="M24 1L27 3L16 18L13 16Z" fill="L"/><path d="M11 14L18 19C17 24 13 25 10 24C8 21 8 17 11 14Z" fill="D"/>'],
	"depot":[BUILD,'<path d="M1 12L16 3L31 12V15H1Z" fill="H"/><path d="M4 15H28V29H4Z" fill="D"/><path d="M8 18H24V29H8Z" fill="A"/><path d="M8 21H24V22.500H8Z M8 25H24V26.500H8Z" fill="D"/>'],
	"mine":[BUILD,'<path d="M4 20C4 13 28 13 28 20V25H4Z" fill="D"/><path d="M4 20C4 13 28 13 28 20Z" fill="L"/><circle cx="16" cy="14" r="3.400" fill="#e2483d"/><path d="M16 9V2 M9 10L5 4 M23 10L27 4" stroke="A" stroke-width="2.400"/><path d="M1 26H31V29H1Z" fill="A"/>'],
	"tank_mine":[BUILD,'<path d="M2 17H30V25H2Z" fill="D"/><path d="M2 17C2 13 30 13 30 17V19H2Z" fill="L"/><path d="M11 11H21V15H11Z" fill="A"/><path d="M4 2H28V8H4Z" fill="A"/><circle cx="8" cy="5" r="1.700" fill="D"/><circle cx="13.300" cy="5" r="1.700" fill="D"/><circle cx="18.700" cy="5" r="1.700" fill="D"/><circle cx="24" cy="5" r="1.700" fill="D"/><path d="M1 26H31V29H1Z" fill="A"/>'],
	"eye":[MOVE,'<path d="M1 16C7 5 25 5 31 16C25 27 7 27 1 16Z" fill="L"/><circle cx="16" cy="16" r="7" fill="A"/><circle cx="16" cy="16" r="3.400" fill="D"/><circle cx="18.500" cy="13.500" r="1.700" fill="#fff"/>'],
	"ship":[MOVE,'<path d="M16 0L21 9V22L28 27V30H21L18 27H14L11 30H4V27L11 22V9Z" fill="L"/><path d="M16 0L21 9V22L28 27V30H21L18 27H16Z" fill="D"/><path d="M13 10H19V15H13Z" fill="A"/><path d="M13 28L16 32L19 28Z" fill="#ff8a3c"/>'],
	"pause":[MOVE,'<path d="M6 4H13V28H6Z M19 4H26V28H19Z" fill="L"/><path d="M6 4H9V28H6Z M19 4H22V28H19Z" fill="A"/>'],
	"menu":[MOVE,'<path d="M3 5H29V9.500H3Z M3 14H29V18.500H3Z M3 23H29V27.500H3Z" fill="L"/><path d="M3 5H8V9.500H3Z M3 14H8V18.500H3Z M3 23H8V27.500H3Z" fill="A"/>'],
	"ammo":[FIRE,'<path d="M3 29V13L6 5L9 13V29Z M12 29V11L16 2L20 11V29Z M23 29V13L26 5L29 13V29Z" fill="A"/><path d="M3 13L6 5L9 13Z M12 11L16 2L20 11Z M23 13L26 5L29 13Z" fill="L"/><path d="M3 13H5.500V29H3Z M12 11H15V29H12Z M23 13H25.500V29H23Z" fill="H"/>'],
	"rockets":[FIRE,'<path d="M5 12H21L31 16L21 20H5Z" fill="L"/><path d="M5 16H31L21 20H5Z" fill="D"/><path d="M21 12L31 16L21 20Z" fill="A"/><path d="M1 6L8 12H4Z M1 26L8 20H4Z" fill="A"/><path d="M0 13L4 16L0 19Z" fill="H"/>'],
}
const SAME={"Koax":"tank_mg","repair":"service","grenades":"grenade","bandages":"bandage","kits":"service","sandbags":"sacks","mines":"mine","cannon_ammo":"AT","mg":"tank_mg"}

static func image(id,size=64):
	id=SAME.get(id,id)
	var entry=ART.get(id,ART.cannon)
	var art=entry[1]
	for pair in [["L","#dbe7ee"],["D","#6d8496"],["A",entry[0][0]],["H",entry[0][1]]]:
		art=art.replace('"%s"'%pair[0],'"%s"'%pair[1])
	var picture=Image.new()
	# Dunkler Umriss, damit das Bild auf jedem Grund steht.
	picture.load_svg_from_string('<svg width="32" height="32" viewBox="-1 -1 34 34" xmlns="http://www.w3.org/2000/svg">%s</svg>'%art,size/32.0)
	return picture

static func texture(id):
	return ImageTexture.create_from_image(image(id))
