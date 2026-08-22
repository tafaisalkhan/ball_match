import json
import random

colors = ["red", "blue", "green", "yellow", "purple", "orange", "pink", "cyan", "lava", "rainbow", "galaxy", "gold", "deepblue", "candy", "crystal"]

levels = []

for i in range(200):
    num_colors = 3 + (i // 15)
    if num_colors > 12:
        num_colors = 12
        
    level_colors = random.sample(colors, num_colors)
    
    capacity = 4
    empty_tubes = 2
    if i < 5:
        empty_tubes = 1
    
    levels.append({
        "id": i + 1,
        "capacity": capacity,
        "empty": empty_tubes,
        "colors": level_colors,
        "par_moves": num_colors * 5 + random.randint(5, 10)
    })

with open('C:/Users/Supreme Traders/Documents/project/godot/tubeball_complete/data/levels/universal_levels.json', 'w') as f:
    json.dump({"levels": levels}, f, indent=4)
