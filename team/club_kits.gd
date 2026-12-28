class_name CHKClubKits
extends RefCounted

const SHADER = preload("kit.gdshader")
const GLYPHS = preload("assets/glyphs.png")
const MASK = preload("assets/mask.png")
const DECAL_UV = preload("assets/decal_uv.png")
const CREST = preload("assets/club_chk.png")
const CREST_EXAMPLE = preload("assets/club_exemple.png")
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const PALETTES := {
 "CHK": {
  "home":["044e57","04333c","044e57","05242b","f1bd65","161e22","f1bd65","f6f1de"],
  "away":["e7e6d9","123a44","e7e6d9","123a44","0e6976","171a1e","c39248","102f3c"],
  "third":["252733","252733","252733","151620","bdaeec","1f2330","bdaeec","ffffff"],
  "keeper":["edac24","293039","edac24","17252a","f5e1b5","151b20","edac24","111c24"]
 },
 "EXEMPLE": {
  "home":["294ba1","182b59","294ba1","15264d","f6edda","18232e","d3d8e2","ffffff"],
  "away":["e9e9ea","e9e9ea","e9e9ea","344c87","294ba1","1f2230","a7b5cf","15264d"],
  "third":["ad3c4f","1d1b2b","ad3c4f","361722","f2a366","211e21","f2a366","ffffff"]
 }
}
const KEYS := ["shirt","shorts","socks","trim","accent","boots","studs","lettering"]
static var decal_cache := {}
static var glyph_image: Image
static var mask_cache := {}
static func _maps(material_name: String) -> Array:
 if not material_name.begins_with("CHK_LEGACY_"): return [MASK,DECAL_UV]
 if mask_cache.has(material_name): return mask_cache[material_name]
 var folder := SHADER.resource_path.get_base_dir().path_join("assets/legacy")
 var mask := load(folder.path_join(material_name+"_mask.png")) as Texture2D
 var uv_map := load(folder.path_join(material_name+"_decal.png")) as Texture2D
 if mask==null || uv_map==null: return []
 mask_cache[material_name]=[mask,uv_map]
 return mask_cache[material_name]
static func _text_bitmap(value: String, area: Vector2i) -> Image:
 if glyph_image == null:
  glyph_image = GLYPHS.get_image()
  glyph_image.convert(Image.FORMAT_RGBA8)
 var v := value.to_upper().substr(0, 16)
 var raw := Image.create_empty(maxi(1,v.length()*100),160,false,Image.FORMAT_RGBA8)
 raw.fill(Color.TRANSPARENT)
 for i in v.length():
  var k := ALPHABET.find(v.substr(i,1))
  if k < 0: continue
  raw.blit_rect(glyph_image,Rect2i((k%6)*100,int(k/6.0)*160,100,160),Vector2i(i*100,0))
 var scale_factor := minf(float(area.x)/raw.get_width(),float(area.y)/raw.get_height())
 raw.resize(maxi(1,int(raw.get_width()*scale_factor)),maxi(1,int(raw.get_height()*scale_factor)),Image.INTERPOLATE_LANCZOS)
 var result := Image.create_empty(area.x,area.y,false,Image.FORMAT_RGBA8)
 result.fill(Color.TRANSPARENT)
 result.blit_rect(raw,Rect2i(Vector2i.ZERO,raw.get_size()),(area-raw.get_size())/2)
 return result

static func _decals(name: String, number: int, crest: Texture2D) -> ImageTexture:
 var key := "%s|%d|%d" % [name,number,crest.get_instance_id()]
 if decal_cache.has(key): return decal_cache[key]
 var d := Image.create_empty(1024,1024,false,Image.FORMAT_RGBA8)
 d.fill(Color.TRANSPARENT)
 for item in [[str(number),Rect2i(0,0,512,512)],[name,Rect2i(512,0,512,128)],[str(number),Rect2i(512,128,256,256)]]:
  var image := _text_bitmap(item[0],item[1].size)
  d.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),item[1].position)
 var badge := crest.get_image()
 badge.convert(Image.FORMAT_RGBA8)
 badge.resize(240,240,Image.INTERPOLATE_LANCZOS)
 d.blit_rect(badge,Rect2i(Vector2i.ZERO,badge.get_size()),Vector2i(776,136))
 var texture := ImageTexture.create_from_image(d)
 if decal_cache.size() >= 48: decal_cache.clear()
 decal_cache[key]=texture
 return texture

# Used for new CHK_KIT_V1 assets only. Returns false if asset is incompatible.
# Every instance owns its shader material; skin and animation are untouched.
static func apply_palette(player: Node, colors: Array, shirt_name: String, number: int, crest: Texture2D=CREST) -> bool:
 if colors.size()!=KEYS.size() || number<0 || number>99 || crest==null: return false
 for c in colors:
  if not Color.html_is_valid(str(c)): return false
 var meshes := player.find_children("*","MeshInstance3D",true,false)
 if player is MeshInstance3D: meshes.push_front(player)
 var found := false
 var decal_texture := _decals(shirt_name,number,crest)
 for mesh_instance: MeshInstance3D in meshes:
  if mesh_instance.mesh==null: continue
  for i in mesh_instance.mesh.get_surface_count():
   var original := mesh_instance.mesh.surface_get_material(i) as StandardMaterial3D
   if original==null || not original.resource_name.begins_with("CHK_") || original.albedo_texture==null: continue
   var maps := _maps(original.resource_name)
   if maps.is_empty(): continue
   var m := ShaderMaterial.new()
   m.shader=SHADER
   m.set_shader_parameter("identity_atlas",original.albedo_texture)
   m.set_shader_parameter("original_tint",original.albedo_color)
   m.set_shader_parameter("cloth_mask",maps[0])
   m.set_shader_parameter("decal_coords",maps[1])
   m.set_shader_parameter("decals",decal_texture)
   for k in KEYS.size(): m.set_shader_parameter(KEYS[k],Color.html(str(colors[k])))
   mesh_instance.set_surface_override_material(i,m)
   found=true
 return found

static func apply(player: Node, club_id: String, variant: String, shirt_name: String, number: int) -> bool:
 if not PALETTES.has(club_id) || not PALETTES[club_id].has(variant): return false
 return apply_palette(player,PALETTES[club_id][variant],shirt_name,number,CREST if club_id=="CHK" else CREST_EXAMPLE)
