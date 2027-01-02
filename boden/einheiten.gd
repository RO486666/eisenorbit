extends RefCounted
## Alle Einheiten der Front an einer Stelle: was das Landeschiff bringt und was Fahrzeuge können.
## Preise sind erste Spielwerte und dürfen sich beim Testen ändern.

const LIST=[
	{"name":"Schützen","role":"Schützen","count":6,"cost":60,"text":"nehmen Stellungen und halten sie"},
	{"name":"MG-Trupp","role":"MG","count":3,"cost":55,"text":"zwingt Gegner in Deckung"},
	{"name":"Panzerjäger","role":"Panzerjäger","count":2,"cost":70,"text":"Raketen auf Fahrzeuge, 38 m"},
	{"name":"Scharfschütze","role":"Scharfschütze","count":1,"cost":50,"text":"sieht weit, trifft einzeln, 45 m"},
	{"name":"Pioniere","role":"Pioniere","count":2,"cost":40,"text":"bauen, reparieren, legen Minen"},
	{"name":"Sanitäter","role":"Sanitäter","count":1,"cost":25,"text":"heilt und birgt Verwundete"},
	{"name":"Aufklärer","role":"Aufklärer","count":1,"cost":25,"text":"sieht weit, lenkt Artillerie"},
	{"name":"Schildträger","role":"Schildträger","count":1,"cost":90,"text":"trägt eine Schutzkuppel mit"},
	{"name":"Transporter","vehicle":"apc","cost":120,"text":"bringt 8 Soldaten schnell nach vorn"},
	{"name":"Kampfpanzer","vehicle":"panzer","cost":220,"text":"dicke Front, starke Kanone"},
	{"name":"Flakpanzer","vehicle":"flak","cost":170,"text":"Schnellfeuer gegen Trupps, 40 m"},
	{"name":"Haubitze","vehicle":"art","cost":240,"text":"trifft Stellungen aus 110 m"},
]

const VEHICLES={
	"panzer":{"name":"Kampfpanzer","pace":4.6,"Front":105,"Seite":65,"Heck":35,"reach":45},
	"apc":{"name":"Transporter","pace":7.4,"Front":62,"Seite":42,"Heck":28,"reach":30},
	"flak":{"name":"Flakpanzer","pace":5.2,"Front":72,"Seite":48,"Heck":30,"reach":40},
	"art":{"name":"Haubitze","pace":3.6,"Front":60,"Seite":42,"Heck":28,"reach":110},
	"flame":{"name":"Flammenpanzer","pace":5.0,"Front":105,"Seite":60,"Heck":30,"reach":17},
}
