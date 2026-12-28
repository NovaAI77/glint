class_name Themes
## The packs that come with the game. To add one, put its pictures in art/packs/<name>
## and copy an entry. Tiles go in this order, to suit the frame colors:
## pink/red, gold/yellow, cyan, violet, green, orange.
const ORDER := ["Nightclub", "Dogs"]
const ALL := {
	"Nightclub": {
		"tiles": "res://art/tile%d.jpg",
		"backgrounds": [["res://art/backgrounds/01_club.jpg", .5]], # picture, and where its subject is from left (0) to right (1)
		"bomb": "res://art/bomb.jpg",
		"club": true,    # beams, mirror ball and smoke
		"record": true,  # tile 4 is a record that can spin
	},
	"Dogs": {
		"tiles": "res://art/packs/dogs/tile%d.jpg",
		"backgrounds": [["res://art/packs/dogs/bg1.jpg", .22], ["res://art/packs/dogs/bg2.jpg", .635]],
		"bomb": "res://art/packs/dogs/bomb.jpg",
		"bomber": "res://art/packs/dogs/terrier.png", # who comes out when the bomb goes off
		"club": false,
		"record": false,
		# A sound for each tile, picked at random from the numbered files, and one for everybody at once.
		"voices": ["golden", "pug", "husky", "dalmatian", "pitbull", "lab"],
		"voice_path": "res://sfx/dogs/%s_%d.wav",
		"voice_takes": 4,
		"everybody": "res://sfx/dogs/all.wav",
	},
}
