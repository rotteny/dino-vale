extends SceneTree
## Prepara as texturas de solo do ambientCG (CC0, versão 1K-JPG, só o mapa de cor) para o estilo
## low-poly do jogo: reduz para 512 px, baixa o contraste e puxa a cor média para a paleta do
## chão. O tiling do ambientCG já é contínuo; o shader do chão (ground_blend.gdshader) mistura duas escalas.
## Uso (as pastas x_<Nome> são o zip extraído de https://ambientcg.com/get?file=<Nome>_1K-JPG.zip):
##   SOLO_DIR=<pasta com x_Grass001, x_Ground048, x_Gravel023> \
##     godot --headless --path . --script tools/natureza/build_solo.gd
## Saída: assets/textures/ground/.

const OUT_DIR: String = "res://assets/textures/ground/"
const SIZE: int = 512
## Quanto do contraste original fica (1 = igual ao original).
const CONTRAST: float = 0.5
## Nome do ambientCG -> [arquivo de saída, cor média desejada].
const MAPS: Dictionary = {
	"Grass001": ["ground_grass", Color(0.42, 0.5, 0.34)],
	"Ground048": ["ground_dirt", Color(0.45, 0.35, 0.25)],
	"Gravel023": ["ground_gravel", Color(0.52, 0.5, 0.46)],
}


func _initialize() -> void:
	var dir := OS.get_environment("SOLO_DIR")
	if dir == "":
		printerr("Defina SOLO_DIR.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for source: String in MAPS:
		var image := Image.load_from_file("%s/x_%s/%s_1K-JPG_Color.jpg" % [dir, source, source])
		image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGB8)
		var target: Color = MAPS[source][1]
		var mean := _mean(image)
		for y in SIZE:
			for x in SIZE:
				var c := image.get_pixel(x, y)
				image.set_pixel(x, y, Color(
					clampf(target.r + (c.r - mean.r) * CONTRAST, 0.0, 1.0),
					clampf(target.g + (c.g - mean.g) * CONTRAST, 0.0, 1.0),
					clampf(target.b + (c.b - mean.b) * CONTRAST, 0.0, 1.0)))
		image.save_jpg(ProjectSettings.globalize_path(OUT_DIR + MAPS[source][0] + ".jpg"), 0.92)
		print(source, " -> ", MAPS[source][0], " media ", mean)
	quit()


func _mean(image: Image) -> Color:
	var sum := Vector3.ZERO
	for y in SIZE:
		for x in SIZE:
			var c := image.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
	sum /= float(SIZE * SIZE)
	return Color(sum.x, sum.y, sum.z)
