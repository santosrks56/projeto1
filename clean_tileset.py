from PIL import Image
import numpy as np

def clean_tileset(input_path, output_path):
    """
    Remove gray grid lines from tileset and replace with transparency.
    """
    # Open the image
    img = Image.open(input_path)
    
    # Convert to RGBA if not already
    if img.mode != 'RGBA':
        img = img.convert('RGBA')
    
    # Convert to numpy array for easier manipulation
    img_array = np.array(img)
    
    # Define gray color range for grid lines (adjust these values based on actual grid color)
    # Gray lines typically have R=G=B values
    gray_threshold = 30  # Allow some variation
    
    # Create a mask for gray pixels
    r, g, b, a = img_array[:,:,0], img_array[:,:,1], img_array[:,:,2], img_array[:,:,3]
    
    # Check if pixel is gray (R ≈ G ≈ B)
    is_gray = (np.abs(r - g) < gray_threshold) & (np.abs(g - b) < gray_threshold) & (np.abs(r - b) < gray_threshold)
    
    # Check if gray is relatively dark (grid lines are typically darker gray)
    is_dark_gray = is_gray & (r < 150) & (g < 150) & (b < 150)
    
    # Set alpha to 0 for gray grid line pixels
    img_array[is_dark_gray, 3] = 0
    
    # Convert back to PIL Image
    cleaned_img = Image.fromarray(img_array)
    
    # Save the cleaned image
    cleaned_img.save(output_path)
    print(f"Cleaned image saved to: {output_path}")

if __name__ == "__main__":
    input_path = "g:/PROJETOS/GODOT/CERTO/Metroidvania/ProjetoPrincipal/Texturas/Tiles/FlorestaInicial.png"
    output_path = "g:/PROJETOS/GODOT/CERTO/Metroidvania/ProjetoPrincipal/Texturas/Tiles/FlorestaInicial_Clean.png"
    
    clean_tileset(input_path, output_path)
