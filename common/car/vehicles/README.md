# Vehicles

Models from the **Free Low Poly Vehicles Pack**, by Raphael Gonçalves (RGS_Dev):
https://rgsdev.itch.io/free-low-poly-vehicles-pack

CC0 license (`LICENSE.txt`): they can be used, changed and sold without giving credit.

## Changing the car

- **While playing:** on the test tracks, C goes to the next one.
- **For good:** open `common/car/car_model.tscn`, select **CarModel** and drag another `.fbx` to **Vehicle**.

This only changes how it looks. They all drive the same and crash with the same box.
The bus, the trucks, the limousine, the fire truck and the monster truck are bigger than that box, so C
skips them. They are useful for city traffic.

## Adding your own model

- Each wheel must be a separate mesh with `wheel` in its name. The ones that steer also need `front`.
- The ground is at Y = 0.
- **Vehicle Scale** changes the size, and **Vehicle Turn** rotates it if it faces another way.
