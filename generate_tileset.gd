@tool
extends EditorScript

func _run():
	var tileset_path = "res://Texturas/Tiles/Floresta_Sakura.tres"
	var texture_path = "res://Texturas/Tiles/FlorestaInicial_Clean.png"
	
	# Create new TileSet
	var tileset = TileSet.new()
	
	# Configure tile size
	tileset.tile_size = Vector2i(32, 32)
	
	# Create physics layer
	tileset.add_physics_layer(0)
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 1)
	
	# Load texture
	var texture = load(texture_path)
	if not texture:
		print("Error: Could not load texture at ", texture_path)
		return
	
	# Get texture dimensions
	var texture_width = texture.get_width()
	var texture_height = texture.get_height()
	
	# Calculate number of tiles
	var tiles_x = texture_width / 32
	var tiles_y = texture_height / 32
	
	print("Texture size: ", texture_width, "x", texture_height)
	print("Tiles: ", tiles_x, "x", tiles_y)
	
	# Create source from texture
	var source = TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(32, 32)
	
	# Process each tile
	for y in range(tiles_y):
		for x in range(tiles_x):
			var atlas_coords = Vector2i(x, y)
			
			# Create tile data
			var tile_data = TileSetAtlasSource.new()
			
			# Add tile to source
			source.create_tile(atlas_coords)
			
			# Get the tile data
			var tile_data_obj = source.get_tile_data(atlas_coords, 0)
			
			# Check if tile has visible pixels at the top (for collision)
			if has_visible_pixels_at_top(texture, x, y):
				# Create collision polygon for ground/ramp
				var collision_shape = TileData.new()
				var collision_polygon = PackedVector2Array()
				
				# Detect if it's a ramp or flat ground
				var ramp_type = detect_ramp_type(texture, x, y)
				
				match ramp_type:
					"flat":
						# Full top collision
						collision_polygon = PackedVector2Array([
							Vector2(0, 0),
							Vector2(32, 0),
							Vector2(32, 32),
							Vector2(0, 32)
						])
					"ramp_up_left":
						# Ramp going up from left to right
						collision_polygon = PackedVector2Array([
							Vector2(0, 32),
							Vector2(32, 0),
							Vector2(32, 32)
						])
					"ramp_up_right":
						# Ramp going up from right to left
						collision_polygon = PackedVector2Array([
							Vector2(0, 0),
							Vector2(32, 32),
							Vector2(0, 32)
						])
					_:
						# Default full collision
						collision_polygon = PackedVector2Array([
							Vector2(0, 0),
							Vector2(32, 0),
							Vector2(32, 32),
							Vector2(0, 32)
						])
				
				# Add collision polygon to physics layer 0
				tile_data_obj.set_collision_polygons_count(0, 1)
				tile_data_obj.set_collision_polygon(0, 0, collision_polygon)
				
				print("Added collision for tile at ", atlas_coords, " (type: ", ramp_type, ")")
	
	# Add source to tileset
	tileset.add_source(source, 0)
	
	# Save tileset resource
	var error = ResourceSaver.save(tileset, tileset_path)
	if error == OK:
		print("TileSet saved successfully to: ", tileset_path)
	else:
		print("Error saving TileSet: ", error)

func has_visible_pixels_at_top(texture: Texture2D, tile_x: int, tile_y: int) -> bool:
	# Get image data
	var image = texture.get_image()
	
	# Check top 4 pixels of the tile for visible pixels
	var start_x = tile_x * 32
	var start_y = tile_y * 32
	
	var visible_count = 0
	for x in range(start_x, start_x + 32):
		for y in range(start_y, start_y + 4):  # Check top 4 pixels
			var pixel = image.get_pixel(x, y)
			if pixel.a > 0.1:  # If pixel is visible
				visible_count += 1
				if visible_count >= 5:  # Need at least 5 visible pixels
					return true
	
	return false

func detect_ramp_type(texture: Texture2D, tile_x: int, tile_y: int) -> String:
	# Get image data
	var image = texture.get_image()
	
	var start_x = tile_x * 32
	var start_y = tile_y * 32
	
	# Sample points to detect ramp shape
	var left_height = 0
	var right_height = 0
	
	# Check left side
	for y in range(start_y, start_y + 32):
		var pixel = image.get_pixel(start_x, y)
		if pixel.a > 0.1:
			left_height = y - start_y
			break
	
	# Check right side
	for y in range(start_y, start_y + 32):
		var pixel = image.get_pixel(start_x + 31, y)
		if pixel.a > 0.1:
			right_height = y - start_y
			break
	
	# Determine ramp type
	if abs(left_height - right_height) < 3:
		return "flat"
	elif left_height > right_height:
		return "ramp_up_left"
	else:
		return "ramp_up_right"
